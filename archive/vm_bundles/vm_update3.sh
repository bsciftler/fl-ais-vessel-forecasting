#!/usr/bin/env bash
# Update 3: restructured FL pipeline (fl_core + tests + tuning + final runs + analysis).
set -e; cd ~/paper3; mkdir -p scripts
cat > scripts/fl_core.py <<'EOF_FL_CORE_PY'
"""Core library for the vessel-level federated forecasting study.

Imported by train_fl.py (experiments) and test_fl.py (correctness checks).

Conventions
-----------
* One client = one vessel (MMSI). Windows are sorted by (split, client, time);
  split 0 = train, 1 = validation, 2 = test.
* Each window: 10 one-minute history steps -> displacement 5 minutes ahead.
* Every learned model predicts the RESIDUAL over the constant speed/course (CV) forecast,
  in a course-aligned frame (along-track, cross-track to starboard). The output layer is
  zero-initialised, so every learned model starts exactly at the CV baseline and validation-
  based selection can always fall back to it.
* Stacked parameters: every tensor has a leading client dimension C. All clients of a round
  train in parallel with batched matmuls; Adam is element-wise and gradient clipping is done
  per client, so this is mathematically identical to training the clients one by one.
"""
import math
import os
import time

import numpy as np
import pandas as pd
import torch

SLOW_KN = 3.0
FEATURES = ["step_along_m", "step_cross_m", "sog_kn", "sin_rel_cog", "cos_rel_cog"]


# ============================================================================ data
def course_frame(X, Y, CV):
    """Rotate each window into its own along-track / cross-track (starboard +) frame.

    Reference course uses only information available at forecast time: AIS COG at "now"
    when underway (SOG > SLOW_KN) and valid; otherwise the direction of the last 3 minutes
    of track. Rotations preserve Euclidean distances, so errors in metres are unchanged."""
    X = np.array(X, dtype=np.float32, copy=True)
    sn, cs = X[:, -1, 3], X[:, -1, 4]
    chord = X[:, -3:, :2].sum(1)
    use_cog = (sn ** 2 + cs ** 2 > 0.25) & (X[:, -1, 2] > SLOW_KN)
    th = np.where(use_cog, np.arctan2(sn, cs), np.arctan2(chord[:, 0], chord[:, 1]))
    s, c = np.sin(th).astype(np.float32), np.cos(th).astype(np.float32)

    def rot(v, s, c):  # (east, north) -> (along, cross-to-starboard)
        e, n = v[..., 0], v[..., 1]
        return np.stack([e * s + n * c, e * c - n * s], -1).astype(np.float32)

    X[:, :, :2] = rot(X[:, :, :2], s[:, None], c[:, None])
    sa, ca = X[:, :, 3].copy(), X[:, :, 4].copy()          # unknown COG stays (0, 0)
    X[:, :, 3] = sa * c[:, None] - ca * s[:, None]          # sin(cog - course)
    X[:, :, 4] = ca * c[:, None] + sa * s[:, None]          # cos(cog - course)
    return X, rot(Y, s, c), rot(CV, s, c)


class Data:
    """All windows on the GPU, normalised with training-split statistics."""

    def __init__(self, arrays, ves, device, rotate=True, residual=True):
        X = np.array(arrays["X"], dtype=np.float32)
        Y = np.array(arrays["Y"], dtype=np.float32)
        CV = np.array(arrays["CV"], dtype=np.float32)
        client = np.asarray(arrays["client"]).astype(np.int64)
        split = np.asarray(arrays["split"]).astype(np.int64)
        turn = np.asarray(arrays["turn"]).astype(bool)
        key = split * (int(client.max()) + 1) + client
        if np.any(np.diff(key) < 0):
            raise ValueError("windows must be sorted by (split, client)")
        self.device, self.rotate, self.residual = device, rotate, residual
        self.ves, self.N = ves, len(ves)
        # motion category for reporting: 0 straight, 1 turning, 2 low-speed
        cat = np.where(X[:, -1, 2] <= SLOW_KN, 2, turn.astype(np.int64))
        if rotate:
            X, Y, CV = course_frame(X, Y, CV)
        tr = split == 0
        flat = X[tr].reshape(-1, X.shape[-1])
        self.xm, self.xs = flat.mean(0), flat.std(0) + 1e-6
        if residual:
            T = Y - CV                                         # not centred: 0 == CV
            self.ym = np.zeros(2, np.float32)
            self.ys = np.sqrt((T[tr] ** 2).mean(0)) + 1e-6
        else:
            T = Y
            self.ym, self.ys = T[tr].mean(0), T[tr].std(0) + 1e-6

        def t(a, dt=torch.float32):
            return torch.as_tensor(np.ascontiguousarray(a), dtype=dt, device=device)

        self.X = t((X - self.xm) / self.xs)
        self.T = t((T - self.ym) / self.ys)
        self.Y, self.CV = t(Y), t(CV)
        self.YM, self.YS = t(self.ym), t(self.ys)
        self.client, self.cat = t(client, torch.long), t(cat, torch.long)
        self.start, self.count, self.rng = {}, {}, {}
        for s in range(3):
            lo, hi = int(np.searchsorted(split, s, "left")), int(np.searchsorted(split, s, "right"))
            c = client[lo:hi]
            self.start[s] = t(lo + np.searchsorted(c, np.arange(self.N), "left"), torch.long)
            self.count[s] = t(np.bincount(c, minlength=self.N), torch.long)
            self.rng[s] = (lo, hi)
        if not (bool((self.count[0] > 0).all()) and bool((self.count[2] > 0).all())):
            raise ValueError("every client needs at least one train and one test window")
        self.has_val = self.count[1] > 0
        self.ntrain = self.count[0].double()
        self.sparse = t((ves.group == "sparse").values, torch.bool)

    @classmethod
    def load(cls, folder, device, **kw):
        d = np.load(os.path.join(folder, "windows.npz"))
        ves = pd.read_csv(os.path.join(folder, "vessels.csv"), index_col="client")
        return cls({k: d[k] for k in d.files}, ves, device, **kw)

    def sample_idx(self, cl, B, gen):
        """B random training-window indices for each client in cl (with replacement)."""
        st, ct = self.start[0][cl], self.count[0][cl]
        r = torch.rand(len(cl), B, generator=gen, device=self.device)
        off = torch.minimum((r * ct[:, None]).long(), ct[:, None] - 1)
        return st[:, None] + off

    def sample(self, cl, B, gen):
        idx = self.sample_idx(cl, B, gen)
        return self.X[idx], self.T[idx]

    def sample_pooled(self, B, gen):
        lo, hi = self.rng[0]
        idx = torch.randint(lo, hi, (1, B), generator=gen, device=self.device)
        return self.X[idx], self.T[idx]

    def to_metres(self, pred, lo, hi):
        p = pred * self.YS + self.YM
        return p + self.CV[lo:hi] if self.residual else p


# ============================================================================ model
def param_shapes(F, H):
    return {"W_ih": (F, 3 * H), "W_hh": (H, 3 * H), "b_ih": (1, 3 * H), "b_hh": (1, 3 * H),
            "W_o": (H, 2), "b_o": (1, 2)}


def n_params(F, H):
    return sum(math.prod(s) for s in param_shapes(F, H).values())


def init_params(C, H, gen, device, zero_head=True, F=len(FEATURES)):
    """PyTorch-default uniform init, identical for all C clients; optional zero output head."""
    k = 1 / math.sqrt(H)
    p = {n: ((torch.rand((1,) + s, generator=gen, device=device) * 2 - 1) * k).repeat(C, 1, 1)
         for n, s in param_shapes(F, H).items()}
    if zero_head:
        p["W_o"].zero_()
        p["b_o"].zero_()
    return p


def forward(p, x):
    """Stacked GRU + linear head. p: params with leading dim C; x: (C,B,T,F) -> (C,B,2).
    Gate equations match torch.nn.GRU (r, z, n order; reset gate applied to W_hn h + b_hn)."""
    C, B, T, _ = x.shape
    H = p["W_hh"].shape[1]
    h = x.new_zeros(C, B, H)
    for i in range(T):
        gi = torch.baddbmm(p["b_ih"], x[:, :, i], p["W_ih"])
        gh = torch.baddbmm(p["b_hh"], h, p["W_hh"])
        ir, iz, inn = gi.chunk(3, -1)
        hr, hz, hn = gh.chunk(3, -1)
        r, z = torch.sigmoid(ir + hr), torch.sigmoid(iz + hz)
        h = (1 - z) * torch.tanh(inn + r * hn) + z * h
    return torch.baddbmm(p["b_o"], h, p["W_o"])


def clone(p):
    return {k: v.detach().clone() for k, v in p.items()}


def expand(p, C):
    return {k: v.detach().expand(C, *v.shape[1:]).clone() for k, v in p.items()}


def client_loss(pred, y, ys, kind="fde"):
    """Mean loss per client, shape (C,). 'fde' = Euclidean error in metres / mean(ys)."""
    if kind == "mse":
        return ((pred - y) ** 2).mean(dim=(1, 2))
    return ((((pred - y) * ys) ** 2).sum(-1) + 1e-6).sqrt().mean(dim=1) / ys.mean()


def clip_per_client(params, max_norm):
    """Gradient-norm clipping computed separately for each client slice."""
    sq = sum((q.grad.reshape(q.shape[0], -1) ** 2).sum(1) for q in params)
    scale = (max_norm / (sq.sqrt() + 1e-6)).clamp(max=1.0)
    for q in params:
        q.grad.mul_(scale.view(-1, *([1] * (q.dim() - 1))))


# ============================================================================ evaluation
@torch.no_grad()
def predict(D, p, s, chunk=512, flat=65536):
    """Normalised predictions for all windows of split s. p: C=1 (shared) or C=N (per client)."""
    lo, hi = D.rng[s]
    out = torch.empty(hi - lo, 2, device=D.device)
    if p["W_ih"].shape[0] == 1:
        for a in range(lo, hi, flat):
            b = min(a + flat, hi)
            out[a - lo:b - lo] = forward(p, D.X[a:b][None])[0]
        return out
    assert p["W_ih"].shape[0] == D.N, "per-client params must have C == number of clients"
    st, ct = D.start[s], D.count[s]
    cmax = int(ct.max()) if len(ct) else 0
    for j in range(0, cmax, chunk):
        act = torch.nonzero(ct > j).squeeze(1)
        pos = j + torch.arange(chunk, device=D.device)
        valid = pos[None, :] < ct[act, None]
        idx = torch.where(valid, st[act, None] + pos[None, :], st[act, None])
        pr = forward({k: v[act] for k, v in p.items()}, D.X[idx])
        out[idx[valid] - lo] = pr[valid]
    return out


@torch.no_grad()
def errors(D, p, s):
    """Final displacement error [m] per window of split s; p=None -> CV baseline."""
    lo, hi = D.rng[s]
    pred = D.CV[lo:hi] if p is None else D.to_metres(predict(D, p, s), lo, hi)
    return torch.linalg.vector_norm(pred - D.Y[lo:hi], dim=1)


def per_client_mean(D, s, err, mask=None):
    lo, hi = D.rng[s]
    cid = D.client[lo:hi]
    if mask is not None:
        cid, err = cid[mask], err[mask]
    n = torch.bincount(cid, minlength=D.N).double()
    tot = torch.bincount(cid, weights=err.double(), minlength=D.N)
    return torch.where(n > 0, tot / n.clamp(min=1), torch.full_like(tot, float("nan")))


def val_errors(D, p):
    return per_client_mean(D, 1, errors(D, p, 1))


def val_score(D, per_client):
    """Selection criterion: vessel-equal mean validation error over vessels with val windows."""
    x = per_client[D.has_val]
    return float(torch.nanmean(x)) if x.numel() else float("nan")


@torch.no_grad()
def test_table(D, p):
    lo, hi = D.rng[2]
    err, cat, cid = errors(D, p, 2), D.cat[lo:hi], D.client[lo:hi]
    df = D.ves[["MMSI", "group", "type_group", "train"]].copy()
    df["n_test"] = D.count[2].cpu().numpy()
    df["fde"] = per_client_mean(D, 2, err).cpu().numpy()
    for k, name in enumerate(["straight", "turning", "slow"]):
        m = cat == k
        df[f"fde_{name}"] = per_client_mean(D, 2, err, m).cpu().numpy()
        df[f"n_{name}"] = torch.bincount(cid[m], minlength=D.N).cpu().numpy()
    return df


# ============================================================================ training
def local_steps(D, p, opt, cl, K, cfg, gen, pooled=False):
    """K optimiser steps for all clients in cl (or one pooled model). Returns mean train loss."""
    tot = 0.0
    for _ in range(K):
        xb, yb = D.sample_pooled(cfg.pooled_batch, gen) if pooled else D.sample(cl, cfg.batch, gen)
        loss = client_loss(forward(p, xb), yb, D.YS, cfg.loss)
        opt.zero_grad(set_to_none=True)
        loss.sum().backward()
        if cfg.clip > 0:
            clip_per_client(list(p.values()), cfg.clip)
        opt.step()
        tot = tot + loss.detach().mean()
    return float(tot) / K


def train_global(D, cfg, gen, cpu_gen, tag):
    """Pooled (centralised) or FedAvg training of one shared model.

    Returns best[sel] for sel in {'fixed','equal'}: the validation-best checkpoint within
    cfg.rounds rounds ('fixed') or within cfg.rounds/frac rounds ('equal' cumulative client
    updates relative to full participation). Round 0 (= CV baseline) is a candidate."""
    fed = cfg.arm == "fedavg"
    frac = cfg.frac if fed else 1.0
    total = math.ceil(cfg.rounds / frac)
    K = cfg.local_steps if fed else cfg.pooled_steps
    NP = n_params(len(FEATURES), cfg.hidden)
    m = max(1, round(frac * D.N))
    gp = init_params(1, cfg.hidden, gen, D.device, zero_head=D.residual)
    if not fed:
        P = {k: v.clone().requires_grad_(True) for k, v in gp.items()}
        opt = torch.optim.Adam(P.values(), lr=cfg.lr)
    v0 = val_score(D, val_errors(D, gp))
    best = {s: dict(val=v0, params=clone(gp), round=0, bytes=0, updates=0) for s in ("fixed", "equal")}
    curve = [dict(round=0, client_updates=0, bytes=0, val=v0, train_loss=float("nan"))]
    updates = nbytes = 0
    t0 = time.time()
    for r in range(1, total + 1):
        if fed:
            cl = torch.randperm(D.N, generator=cpu_gen)[:m].to(D.device)
            p = {k: v.requires_grad_(True) for k, v in expand(gp, m).items()}
            opt = torch.optim.Adam(p.values(), lr=cfg.lr)      # fresh local optimiser each round
            tl = local_steps(D, p, opt, cl, K, cfg, gen)
            if cfg.uniform:
                w = torch.full((m,), 1.0 / m, device=D.device)
            else:
                w = (D.ntrain[cl] / D.ntrain[cl].sum()).float()
            gp = {k: (w.view(-1, 1, 1) * v.detach()).sum(0, keepdim=True) for k, v in p.items()}
            updates += m * K
            nbytes += 2 * m * NP * 4                           # float32 download + upload
        else:
            tl = local_steps(D, P, opt, None, K, cfg, gen, pooled=True)
            gp = {k: v.detach() for k, v in P.items()}
            updates += K
        if r % cfg.eval_every == 0 or r in (cfg.rounds, total):
            v = val_score(D, val_errors(D, gp))
            curve.append(dict(round=r, client_updates=updates, bytes=nbytes, val=v, train_loss=tl))
            for sel, lim in (("fixed", cfg.rounds), ("equal", total)):
                if r <= lim and v < best[sel]["val"]:
                    best[sel] = dict(val=v, params=clone(gp), round=r, bytes=nbytes, updates=updates)
            print(f"[{tag}] round {r}/{total}  train {tl:.4f}  val {v:.1f} m  "
                  f"(best {best['equal']['val']:.1f} @ {best['equal']['round']})  {time.time() - t0:.0f}s",
                  flush=True)
    return best, curve


def train_personal(D, P0, rounds, lr, K, eval_every, cfg, gen, tag):
    """Per-vessel training of N stacked models from P0 (C=1 broadcast, or C=N).

    Used for the Local arm (P0 = fresh init) and for FedAvg + fine-tuning (P0 = global model).
    Selection: every vessel with validation windows keeps its own validation-best checkpoint
    (round 0 = P0 is a candidate); vessels without validation windows use the round with the
    best vessel-mean validation error."""
    N = D.N
    P0 = expand(P0, N) if P0["W_ih"].shape[0] == 1 else clone(P0)
    P = {k: v.requires_grad_(True) for k, v in P0.items()}
    opt = torch.optim.Adam(P.values(), lr=lr)
    allc = torch.arange(N, device=D.device)
    hv = D.has_val

    def cur():
        return {k: v.detach() for k, v in P.items()}

    e = val_errors(D, cur())
    best_err, best = e.clone(), clone(cur())
    best_round = torch.zeros(N, dtype=torch.long, device=D.device)
    g_val, g_best, g_round = val_score(D, e), clone(cur()), 0
    curve = [dict(round=0, client_updates=0, val=g_val, train_loss=float("nan"))]
    updates, t0 = 0, time.time()
    for r in range(1, rounds + 1):
        tl = local_steps(D, P, opt, allc, K, cfg, gen)
        updates += N * K
        if r % eval_every == 0 or r == rounds:
            c = cur()
            e = val_errors(D, c)
            imp = hv & (e < best_err)
            for k in best:
                best[k][imp] = c[k][imp]
            best_err = torch.where(imp, e, best_err)
            best_round[imp] = r
            v = val_score(D, e)
            if v < g_val:
                g_val, g_best, g_round = v, clone(c), r
            curve.append(dict(round=r, client_updates=updates, val=v, train_loss=tl))
            print(f"[{tag}] round {r}/{rounds}  train {tl:.4f}  val {v:.1f} m  "
                  f"(per-vessel selected {val_score(D, best_err):.1f})  {time.time() - t0:.0f}s", flush=True)
    sel = {k: torch.where(hv.view(-1, 1, 1), best[k], g_best[k]) for k in best}
    nv = max(int(hv.sum()), 1)
    info = dict(val_selected=val_score(D, best_err), val_global_round=g_val, global_round=g_round,
                share_val_vessels_kept_round0=float(((best_round == 0) & hv).sum()) / nv,
                median_best_round=float(best_round[hv].float().median()) if bool(hv.any()) else float("nan"))
    return sel, curve, info
EOF_FL_CORE_PY
cat > scripts/train_fl.py <<'EOF_TRAIN_FL_PY'
"""Run one experiment arm. Test-set errors are computed ONCE, on the validation-selected
checkpoints, after training has finished.

  .venv/bin/python scripts/train_fl.py --data work/w8 --arm fedavg --frac 0.25 --seed 1 \
      --tuned work/w8/tuned.json --out runs

arms: cv | local | pooled | fedavg   (fedavg also writes personalised "+FT" results)
Outputs in <out>/<name>/: meta.json, curve*.csv, per_vessel_{fixed,equal}[_ft].csv
A finished run (meta.json with "done": true) is skipped unless --force.
"""
import argparse
import json
import os
import sys
import time

import numpy as np
import pandas as pd
import torch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fl_core as fc  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("--data", required=True)
ap.add_argument("--arm", required=True, choices=["cv", "local", "pooled", "fedavg"])
ap.add_argument("--frac", type=float, default=1.0, help="fedavg participation fraction")
ap.add_argument("--uniform", action="store_true", help="fedavg: equal client weights")
ap.add_argument("--seed", type=int, default=1)
ap.add_argument("--out", default="runs")
ap.add_argument("--tag", default="", help="suffix for the run name (used by tuning)")
ap.add_argument("--tuned", help="JSON with tuned hyper-parameters per arm (overrides defaults)")
ap.add_argument("--force", action="store_true")
# model / optimisation (pre-specified defaults; lr and fedavg local steps are tuned)
ap.add_argument("--hidden", type=int, default=64)
ap.add_argument("--rounds", type=int, default=400)
ap.add_argument("--local-steps", type=int, default=10)
ap.add_argument("--batch", type=int, default=64)
ap.add_argument("--pooled-batch", type=int, default=1024)
ap.add_argument("--pooled-steps", type=int, default=50,
                help="pooled optimiser steps per round (400 x 50 x 1024 = ~8 passes over training data)")
ap.add_argument("--lr", type=float, default=1e-3)
ap.add_argument("--eval-every", type=int, default=10)
ap.add_argument("--loss", choices=["fde", "mse"], default="fde")
ap.add_argument("--clip", type=float, default=5.0, help="per-client gradient-norm clip (0 = off)")
ap.add_argument("--ft-rounds", type=int, default=30, help="fedavg fine-tuning rounds (x10 steps; 0 = off)")
ap.add_argument("--ft-lr", type=float, default=None, help="default: tuned local lr")
ap.add_argument("--no-rotate", action="store_true")
ap.add_argument("--no-residual", action="store_true")
args = ap.parse_args()

if args.tuned:
    tuned = json.load(open(args.tuned))
    for k, v in tuned.get(args.arm, {}).items():
        setattr(args, k, v)
    if args.ft_lr is None:
        args.ft_lr = tuned.get("local", {}).get("lr")
if args.ft_lr is None:
    args.ft_lr = args.lr

if args.arm == "cv":
    name, label = "cv", "CV"
elif args.arm == "fedavg":
    name = f"fedavg_f{args.frac:g}{'_uni' if args.uniform else ''}_s{args.seed}"
    label = f"fedavg {args.frac:g}" + (" uniform" if args.uniform else "")
else:
    name, label = f"{args.arm}_s{args.seed}", args.arm
if args.tag:
    name += f"_{args.tag}"
odir = os.path.join(args.out, name)
mpath = os.path.join(odir, "meta.json")
if not args.force and os.path.exists(mpath) and json.load(open(mpath)).get("done"):
    print(f"skip {name} (already done)")
    sys.exit(0)
os.makedirs(odir, exist_ok=True)

dev = torch.device("cuda" if torch.cuda.is_available() else "cpu")
torch.manual_seed(args.seed)
np.random.seed(args.seed)
gen = torch.Generator(device=dev).manual_seed(args.seed)
cpu_gen = torch.Generator().manual_seed(args.seed)
t0 = time.time()

D = fc.Data.load(args.data, dev, rotate=not args.no_rotate, residual=not args.no_residual)
meta = dict(vars(args), name=name, label=label, n_clients=D.N, n_val_vessels=int(D.has_val.sum()),
            n_params=fc.n_params(len(fc.FEATURES), args.hidden),
            windows=[D.rng[s][1] - D.rng[s][0] for s in range(3)],
            torch=torch.__version__, device=torch.cuda.get_device_name() if dev.type == "cuda" else "cpu",
            cv_val=fc.val_score(D, fc.val_errors(D, None)))
print(f"[{name}] {D.N} vessels ({meta['n_val_vessels']} with validation windows), "
      f"CV validation error {meta['cv_val']:.1f} m", flush=True)


def write(df, fname):
    df.to_csv(os.path.join(odir, fname))


if args.arm == "cv":
    tab = fc.test_table(D, None)
    for sel in ("fixed", "equal"):
        write(tab, f"per_vessel_{sel}.csv")
        meta[f"val_{sel}"], meta[f"bytes_{sel}"] = meta["cv_val"], 0

elif args.arm == "local":
    init = fc.init_params(1, args.hidden, gen, dev, zero_head=D.residual)
    sel_p, curve, info = fc.train_personal(D, init, args.rounds, args.lr, args.local_steps,
                                           args.eval_every, args, gen, name)
    pd.DataFrame(curve).to_csv(os.path.join(odir, "curve.csv"), index=False)
    tab = fc.test_table(D, sel_p)
    for sel in ("fixed", "equal"):
        write(tab, f"per_vessel_{sel}.csv")
        meta[f"val_{sel}"], meta[f"bytes_{sel}"] = info["val_selected"], 0
    meta.update(info)

else:  # pooled / fedavg
    best, curve = fc.train_global(D, args, gen, cpu_gen, name)
    pd.DataFrame(curve).to_csv(os.path.join(odir, "curve.csv"), index=False)
    ft_cache = {}
    for sel in ("fixed", "equal"):
        b = best[sel]
        write(fc.test_table(D, b["params"]), f"per_vessel_{sel}.csv")
        meta.update({f"val_{sel}": b["val"], f"round_{sel}": b["round"],
                     f"bytes_{sel}": b["bytes"], f"updates_{sel}": b["updates"]})
        if args.arm == "fedavg" and args.ft_rounds > 0:
            if b["round"] not in ft_cache:   # fixed == equal when frac = 1: fine-tune once
                ft_p, ft_curve, ft_info = fc.train_personal(D, b["params"], args.ft_rounds, args.ft_lr,
                                                            10, 1, args, gen, f"{name} +FT({sel})")
                ft_cache[b["round"]] = (fc.test_table(D, ft_p), ft_curve, ft_info)
            tab, ft_curve, ft_info = ft_cache[b["round"]]
            write(tab, f"per_vessel_{sel}_ft.csv")
            pd.DataFrame(ft_curve).to_csv(os.path.join(odir, f"curve_ft_{sel}.csv"), index=False)
            meta[f"ft_{sel}"] = ft_info
    meta["val_selected"] = best["equal"]["val"]

meta["seconds"] = time.time() - t0
meta["done"] = True
json.dump(meta, open(mpath, "w"), indent=1, default=float)
print(f"[{name}] done in {meta['seconds']:.0f}s -> {odir}", flush=True)
EOF_TRAIN_FL_PY
cat > scripts/test_fl.py <<'EOF_TEST_FL_PY'
"""Correctness checks for fl_core. Run before any experiment:

  .venv/bin/python scripts/test_fl.py                 # synthetic checks (seconds)
  .venv/bin/python scripts/test_fl.py --data work/w8  # + checks and timing on the real windows
"""
import argparse
import math
import os
import sys
import time

import numpy as np
import pandas as pd
import torch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fl_core as fc  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("--data")
a = ap.parse_args()
torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False
dev = torch.device("cuda" if torch.cuda.is_available() else "cpu")
results = []


def check(name, ok, detail=""):
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'}  {name}  {detail}", flush=True)


def synth(nc=4, per=(30, 8, 12), seed=0):
    """Small sorted dataset; client 3 has no validation windows."""
    rng = np.random.default_rng(seed)
    rows = []
    for s, n in enumerate(per):
        for c in range(nc):
            k = 0 if (s == 1 and c == 3) else n
            rows += [(s, c)] * k
    split, client = map(np.array, zip(*rows))
    N = len(split)
    X = rng.normal(size=(N, 10, 5)).astype(np.float32) * 50
    X[:, :, 2] = rng.uniform(0, 20, size=(N, 10))
    ang = rng.uniform(0, 2 * np.pi, size=(N, 10))
    X[:, :, 3], X[:, :, 4] = np.sin(ang), np.cos(ang)
    Y = (rng.normal(size=(N, 2)) * 300).astype(np.float32)
    CV = (Y + rng.normal(size=(N, 2)) * 80).astype(np.float32)
    turn = rng.random(N) < 0.3
    ves = pd.DataFrame(dict(MMSI=np.arange(nc) + 366000000, group=["sparse", "rich", "rich", "sparse"][:nc],
                            type_group="cargo", train=[1, 10, 10, 2][:nc]),
                       index=pd.Index(range(nc), name="client"))
    return dict(X=X, Y=Y, CV=CV, client=client, split=split, turn=turn), ves


class Cfg:
    batch, pooled_batch, loss, clip = 16, 64, "fde", 0.5


# 1 ---------------------------------------------------------------- GRU equivalence
torch.manual_seed(0)
F, H, B, T = 5, 16, 7, 10
gru, lin = torch.nn.GRU(F, H, batch_first=True), torch.nn.Linear(H, 2)
p = {"W_ih": gru.weight_ih_l0.T[None], "W_hh": gru.weight_hh_l0.T[None],
     "b_ih": gru.bias_ih_l0[None, None], "b_hh": gru.bias_hh_l0[None, None],
     "W_o": lin.weight.T[None], "b_o": lin.bias[None, None]}
x = torch.randn(1, B, T, F)
with torch.no_grad():
    ref = lin(gru(x[0])[0][:, -1])
    out = fc.forward(p, x)[0]
check("stacked GRU == torch.nn.GRU", torch.allclose(ref, out, atol=1e-5),
      f"max diff {float((ref - out).abs().max()):.2e}")

# 2 ---------------------------------------------- stacked training == separate training
g = torch.Generator().manual_seed(1)
P = {k: v.requires_grad_(True) for k, v in fc.init_params(2, 16, g, "cpu", zero_head=False).items()}
S = [{k: v[i:i + 1].detach().clone().requires_grad_(True) for k, v in P.items()} for i in range(2)]
optP = torch.optim.Adam(P.values(), lr=1e-2)
optS = [torch.optim.Adam(s.values(), lr=1e-2) for s in S]
ys = torch.tensor([300.0, 120.0])
for step in range(6):
    xb, yb = torch.randn(2, 8, 10, 5), torch.randn(2, 8, 2)
    l = fc.client_loss(fc.forward(P, xb), yb, ys)
    optP.zero_grad(); l.sum().backward(); fc.clip_per_client(list(P.values()), 0.5); optP.step()
    for i in range(2):
        li = fc.client_loss(fc.forward(S[i], xb[i:i + 1]), yb[i:i + 1], ys)
        optS[i].zero_grad(); li.sum().backward(); fc.clip_per_client(list(S[i].values()), 0.5); optS[i].step()
diff = max(float((P[k][i] - S[i][k][0]).abs().max()) for k in P for i in range(2))
check("stacked Adam + per-client clipping == separate training", diff < 1e-5, f"max diff {diff:.2e}")

# 3 ---------------------------------------------------------------- course frame
hd, v = 37 * math.pi / 180, 10 * 0.514444 * 60
X = np.zeros((2, 10, 5), np.float32)
X[0, :, 0], X[0, :, 1], X[0, :, 2] = v * math.sin(hd), v * math.cos(hd), 10
X[0, :, 3], X[0, :, 4] = math.sin(hd), math.cos(hd)
hd2 = 200 * math.pi / 180                                # slow vessel -> uses 3-min chord
X[1, :, 0], X[1, :, 1], X[1, :, 2] = 30 * math.sin(hd2), 30 * math.cos(hd2), 1.0
Y = np.stack([X[:, 0, 0] * 5, X[:, 0, 1] * 5], -1)
Xr, Yr, CVr = fc.course_frame(X, Y, Y.copy())
check("course frame: straight track -> pure along-track",
      np.allclose(Xr[:, :, 1], 0, atol=1e-3) and (Xr[:, :, 0] > 0).all() and np.allclose(Yr[:, 1], 0, atol=1e-2),
      f"cross max {np.abs(Xr[:, :, 1]).max():.1e}")
check("course frame: own COG becomes (sin, cos) = (0, 1)",
      np.allclose(Xr[0, :, 3], 0, atol=1e-5) and np.allclose(Xr[0, :, 4], 1, atol=1e-5))
arr, _ = synth()
Xr, Yr, CVr = fc.course_frame(arr["X"], arr["Y"], arr["CV"])
check("course frame preserves distances",
      np.allclose(np.hypot(*(Yr - CVr).T), np.hypot(*(arr["Y"] - arr["CV"]).T), rtol=1e-4)
      and np.allclose(np.hypot(*Xr[:, :, :2].transpose(2, 0, 1)), np.hypot(*arr["X"][:, :, :2].transpose(2, 0, 1)),
                      rtol=1e-4, atol=1e-3))

# 4 ------------------------------------------------------- data, zero head, predict paths
arr, ves = synth()
D = fc.Data(arr, ves, dev)
g = torch.Generator(device=dev).manual_seed(2)
p0 = fc.init_params(1, 16, g, dev, zero_head=True)
for s in (1, 2):
    e_cv, e_0 = fc.errors(D, None, s), fc.errors(D, p0, s)
    check(f"zero-head model == CV baseline (split {s})", torch.allclose(e_cv, e_0, atol=1e-3),
          f"max diff {float((e_cv - e_0).abs().max()):.2e} m")
p1 = fc.init_params(1, 16, g, dev, zero_head=False)
for s in (1, 2):
    a1, aN = fc.predict(D, p1, s), fc.predict(D, fc.expand(p1, D.N), s)
    check(f"shared vs per-client prediction paths agree (split {s})", torch.allclose(a1, aN, atol=1e-5))
idx = D.sample_idx(torch.tensor([0, 2, 3], device=dev), 200, g)
ok = bool((D.client[idx] == torch.tensor([0, 2, 3], device=dev)[:, None]).all()) and int(idx.max()) < D.rng[0][1]
check("client sampling stays inside each client's training windows", ok)
vv = fc.val_errors(D, None)
check("vessel without validation windows -> NaN, excluded from val score",
      bool(torch.isnan(vv[3])) and not math.isnan(fc.val_score(D, vv)))
tab = fc.test_table(D, None)
check("test table counts add up", bool((tab[["n_straight", "n_turning", "n_slow"]].sum(1) == tab.n_test).all()))

# 5 ------------------------------------------------------- tiny end-to-end training runs
cfg = argparse.Namespace(arm="fedavg", frac=0.5, uniform=False, rounds=4, local_steps=3, hidden=16,
                         lr=1e-2, eval_every=2, batch=16, pooled_batch=64, pooled_steps=3,
                         loss="fde", clip=5.0)
best, curve = fc.train_global(D, cfg, g, torch.Generator().manual_seed(0), "synthetic-fedavg")
check("fedavg runs; 'equal' budget = rounds / frac", curve[-1]["round"] == 8 and best["fixed"]["round"] <= 4)
cfg.arm = "pooled"
best, curve = fc.train_global(D, cfg, g, torch.Generator().manual_seed(0), "synthetic-pooled")
check("pooled runs", len(curve) >= 2)
sel, curve, info = fc.train_personal(D, p0, 4, 1e-2, 3, 2, cfg, g, "synthetic-local")
check("local / fine-tune runs, selected val <= round-0 val per vessel",
      info["val_selected"] <= curve[0]["val"] + 1e-9)

# 6 ---------------------------------------------------------------- real data
if a.data:
    t0 = time.time()
    D = fc.Data.load(a.data, dev)
    print(f"loaded {a.data} in {time.time() - t0:.0f}s: {D.N} vessels, windows "
          f"{[D.rng[s][1] - D.rng[s][0] for s in range(3)]}, vessels with val {int(D.has_val.sum())}")
    g = torch.Generator(device=dev).manual_seed(0)
    p0 = fc.init_params(1, 64, g, dev, zero_head=True)
    for s in (1, 2):
        e_cv, e_0 = fc.errors(D, None, s), fc.errors(D, p0, s)
        check(f"real data: zero-head == CV (split {s})", torch.allclose(e_cv, e_0, atol=0.05),
              f"CV mean {float(e_cv.mean()):.1f} m")
    print("feature means (train, course frame):", dict(zip(fc.FEATURES, np.round(D.xm, 3))))
    print("residual RMS along/cross [m]:", np.round(D.ys, 1))
    cfg = argparse.Namespace(batch=64, pooled_batch=1024, loss="fde", clip=5.0)
    P = {k: v.requires_grad_(True) for k, v in fc.expand(p0, D.N).items()}
    opt = torch.optim.Adam(P.values(), lr=1e-3)
    if dev.type == "cuda":
        torch.cuda.synchronize()
    t0 = time.time()
    fc.local_steps(D, P, opt, torch.arange(D.N, device=dev), 10, cfg, g)
    if dev.type == "cuda":
        torch.cuda.synchronize()
    print(f"timing: 10 steps for all {D.N} vessels in {time.time() - t0:.2f}s")

print(f"\n{sum(results)}/{len(results)} checks passed")
sys.exit(0 if all(results) else 1)
EOF_TEST_FL_PY
cat > scripts/select_hparams.py <<'EOF_SELECT_HPARAMS_PY'
"""Pick hyper-parameters from the tuning runs by validation error (vessel-equal mean).

pooled / fedavg: validation error of the selected global checkpoint.
local:           validation error at the best common round (not the per-vessel selection,
                 which is optimistic and would favour noisier settings).
Usage: .venv/bin/python scripts/select_hparams.py runs_tune --write work/w8/tuned.json
"""
import argparse
import glob
import json
import os

import pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("runs")
ap.add_argument("--write", required=True)
a = ap.parse_args()

rows = []
for f in glob.glob(os.path.join(a.runs, "*", "meta.json")):
    m = json.load(open(f))
    if not m.get("done"):
        continue
    val = m["val_global_round"] if m["arm"] == "local" else m["val_selected"]
    rows.append(dict(arm=m["arm"], lr=m["lr"], K=m["local_steps"], val=val, cv_val=m["cv_val"],
                     best_round=m.get("global_round", m.get("round_equal")), minutes=m["seconds"] / 60))
df = pd.DataFrame(rows).sort_values(["arm", "val"])
print(df.round(3).to_string(index=False))

grid_lr = sorted(df.lr.unique())
tuned = {}
for arm, g in df.groupby("arm"):
    b = g.iloc[0]
    tuned[arm] = {"lr": float(b.lr)}
    if arm == "fedavg":
        tuned[arm]["local_steps"] = int(b.K)
    edge = b.lr in (grid_lr[0], grid_lr[-1])
    print(f"{arm:7s} -> {tuned[arm]}  val {b.val:.1f} m (CV {b.cv_val:.1f} m)"
          + ("   NOTE: best lr is at the edge of the grid" if edge else ""))
json.dump(tuned, open(a.write, "w"), indent=1)
print("wrote", a.write)
EOF_SELECT_HPARAMS_PY
cat > scripts/analyze.py <<'EOF_ANALYZE_PY'
"""Stage 3 - vessel-equal paired analysis with vessel bootstrap.

Usage: .venv/bin/python scripts/analyze.py runs --out results/fl_summary.md
Per vessel, errors are averaged over seeds first; uncertainty = bootstrap over vessels.
"""
import argparse
import glob
import json
import os

import numpy as np
import pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("runs")
ap.add_argument("--out", default="results/fl_summary.md")
ap.add_argument("--boot", type=int, default=10000)
a = ap.parse_args()
rng = np.random.default_rng(0)
PLEASURE = "sailing/pleasure"
ORDER = ["CV", "local", "pooled", "fedavg 0.25", "fedavg 0.5", "fedavg 1", "fedavg 1 uniform",
         "fedavg 0.25 +FT", "fedavg 0.5 +FT", "fedavg 1 +FT", "fedavg 1 uniform +FT"]


def load(sel):
    rows, metas = [], []
    for mp in sorted(glob.glob(os.path.join(a.runs, "*", "meta.json"))):
        m = json.load(open(mp))
        if not m.get("done") or m.get("tag"):
            continue
        d = os.path.dirname(mp)
        for suffix, label in (("", m["label"]), ("_ft", m["label"] + " +FT")):
            f = os.path.join(d, f"per_vessel_{sel}{suffix}.csv")
            if not os.path.exists(f):
                continue
            df = pd.read_csv(f)
            df["cfg"], df["seed"] = label, (m["seed"] if m["arm"] != "cv" else 0)
            rows.append(df)
            metas.append(dict(cfg=label, seed=m["seed"], bytes=m.get(f"bytes_{sel}", 0),
                              round=m.get(f"round_{sel}"), val=m.get(f"val_{sel}"),
                              kept_cv=(m.get(f"ft_{sel}", {}) if suffix else m).get("share_val_vessels_kept_round0")))
    return pd.concat(rows, ignore_index=True), pd.DataFrame(metas)


def boot_ci(x):
    x = np.asarray(x, float)
    x = x[~np.isnan(x)]
    if len(x) < 2:
        return np.nan, np.nan, np.nan, len(x)
    bs = rng.choice(x, (a.boot, len(x)), replace=True).mean(1)
    return x.mean(), *np.percentile(bs, [2.5, 97.5]), len(x)


def paired(wide, cfgs, ref, sp, title):
    rows = ["", f"### {title}", "",
            "| method | group | mean diff [m] | 95 % CI | vessels | share improved |", "|---|---|---|---|---|---|"]
    for c in cfgs:
        if c == ref:
            continue
        d = wide[c] - wide[ref]
        for g, mask in (("sparse", sp), ("rich", ~sp), ("all", sp | ~sp)):
            mu, lo, hi, n = boot_ci(d[mask])
            rows.append(f"| {c} | {g} | {mu:+.1f} | [{lo:+.1f}, {hi:+.1f}] | {n} | {(d[mask] < 0).mean():.0%} |")
    return rows


out = ["# Federated vs local 5-min displacement forecasting - NY Harbor AIS", ""]
tuned = os.path.join(a.runs, "tuned_used.json")
if os.path.exists(tuned):
    out += [f"Hyper-parameters (selected on validation): `{open(tuned).read().strip()}`", ""]

for sel, title in (("fixed", "Fixed number of rounds"), ("equal", "Equal cumulative client updates")):
    df, meta = load(sel)
    cfgs = [c for c in ORDER if c in set(df.cfg)] + sorted(set(df.cfg) - set(ORDER))
    per = df.groupby(["cfg", "client"]).agg(fde=("fde", "mean"), fs=("fde_straight", "mean"),
                                           ft=("fde_turning", "mean"), fl=("fde_slow", "mean")).reset_index()
    info = df.drop_duplicates("client").set_index("client")[["group", "type_group", "train"]]
    wide = per.pivot(index="client", columns="cfg", values="fde").join(info)
    sp = wide.group == "sparse"
    nseeds = meta.groupby("cfg").seed.nunique()

    out += [f"## {title}", "",
            f"Vessels: {len(wide)} (sparse {int(sp.sum())}, rich {int((~sp).sum())}). Final displacement "
            "error at +5 min in metres; each vessel weighted equally (per-vessel mean over its test windows, "
            "averaged over seeds). Low-speed = SOG <= 3 kn at forecast time; otherwise turning = course "
            "change > 30 deg between 3-min chords.", "",
            "| method | seeds | all | sparse | rich | straight | turning | low-speed | SD over seeds | "
            "MB exchanged | val vessels kept at CV |", "|---|---|---|---|---|---|---|---|---|---|---|"]
    for c in cfgs:
        pc = per[per.cfg == c].set_index("client")
        sm = df[df.cfg == c].groupby("seed").fde.mean()
        mc = meta[meta.cfg == c]
        mb = mc.bytes.astype(float).mean() / 1e6
        kc = mc.kept_cv.dropna()
        out.append(f"| {c} | {nseeds.get(c, 0)} | {pc.fde.mean():.1f} | {pc.fde[sp].mean():.1f} | "
                   f"{pc.fde[~sp].mean():.1f} | {pc.fs.mean():.1f} | {pc.ft.mean():.1f} | {pc.fl.mean():.1f} | "
                   f"{sm.std() if len(sm) > 1 else float('nan'):.2f} | {mb:.0f} | "
                   f"{'' if kc.empty else f'{kc.mean():.0%}'} |")

    for ref in ("local", "CV"):
        if ref in wide:
            out += paired(wide, cfgs, ref, sp,
                          f"Paired difference vs {ref} (negative = better); 95 % CI by vessel bootstrap")
    if "local" in wide:
        w2 = wide[wide.type_group != PLEASURE]
        out += paired(w2, cfgs, "local", w2.group == "sparse",
                      f"Sensitivity: paired difference vs local excluding {PLEASURE} ({len(w2)} vessels)")
        others = [c for c in cfgs if c != "local"]
        out += ["", "### Mean paired difference vs local by vessel type [m] (vessels)", "",
                "| type | " + " | ".join(others) + " |", "|---|" + "---|" * len(others)]
        for tg, wt in wide.groupby("type_group"):
            cells = [f"{(wt[c] - wt['local']).mean():+.1f} ({int((wt[c] - wt['local']).notna().sum())})"
                     for c in others]
            out.append(f"| {tg} | " + " | ".join(cells) + " |")
    out.append("")

os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
open(a.out, "w").write("\n".join(out) + "\n")
print("\n".join(out))
EOF_ANALYZE_PY
cat > scripts/preprocess.py <<'EOF_PREPROCESS_PY'
"""Phase B: turn NYH AIS fixes into 15-min windows (10 min history + 5 min target).

Output: <out>/windows.npz and <out>/vessels.csv
  X     (N,10,5) float32  per-minute step dx,dy [m], SOG [kn], sin COG, cos COG
  Y     (N,2)    float32  displacement after 5 min [m] (east, north), local tangent frame
  CV    (N,2)    float32  constant speed/course prediction of Y [m]
  client(N,) int32        vessel index (row in vessels.csv), eligible vessels only
  split (N,) int8         0 train, 1 val, 2 test (whole passages, chronological)
  turn  (N,) bool         course change > TURN_DEG between the last 3 min of history and the last 3 min of horizon
Rows are sorted by (split, client, time).

Usage (on the VM):
  .venv/bin/python scripts/preprocess.py data/ais_nyh_2023 \
      --train-end 2023-07-09 --val-end 2023-07-16 --out work/w8
"""
import argparse
import os

import numpy as np
import pandas as pd

from cohort_audit import (load, passages, assign_split, type_group,
                          SPARSE_MAX_TRAIN_PASSAGES, HIST_MIN, HOR_MIN)

R_EARTH = 6371008.8
DEG = np.pi / 180
STEP_S = 60
TURN_DEG = 30.0   # direction change between 3-min chords (end of history vs end of horizon)
MAX_STEP_M = 50 * 0.514444 * STEP_S      # >50 kn between minutes = bad fix -> drop window
KN = 0.514444


def resample(g):
    """Passage fixes -> exact 60 s grid (gaps <= 150 s by construction)."""
    t = g.t.values.astype("datetime64[s]").astype(np.int64)
    t, keep = np.unique(t, return_index=True)
    g = g.iloc[keep]
    grid = np.arange(-(-t[0] // STEP_S) * STEP_S, t[-1] + 1, STEP_S)
    if len(grid) < HIST_MIN + HOR_MIN + 1:
        return None
    cog = g.COG.values.astype(float)
    ok = (cog >= 0) & (cog < 360)
    s, c = np.where(ok, np.sin(cog * DEG), 0.0), np.where(ok, np.cos(cog * DEG), 0.0)
    sog = np.clip(np.where(g.SOG.values < 102.2, g.SOG.values, np.nan), 0, 60)
    sog = pd.Series(sog).interpolate(limit_direction="both").fillna(0).values
    f = lambda v: np.interp(grid, t, v)
    return grid, f(g.LAT.values), f(g.LON.values), f(sog), f(s), f(c)


def windows(grid, lat, lon, sog, s, c):
    H, F = HIST_MIN, HOR_MIN
    A = np.arange(H, len(grid) - F)                       # anchor = "now"
    idx = A[:, None] + np.arange(-H, F + 1)               # (n, 16)
    la, lo = lat[idx], lon[idx]
    kx = R_EARTH * DEG * np.cos(la[:, H] * DEG)
    dx = (lo - lo[:, H:H + 1]) * kx[:, None]              # metres east of "now"
    dy = (la - la[:, H:H + 1]) * R_EARTH * DEG            # metres north of "now"
    sx, sy = np.diff(dx, axis=1), np.diff(dy, axis=1)     # (n, 15) per-minute steps
    good = np.hypot(sx, sy).max(1) <= MAX_STEP_M
    hidx = idx[:, 1:H + 1]
    X = np.stack([sx[:, :H], sy[:, :H], sog[hidx], s[hidx], c[hidx]], -1)
    Y = np.stack([dx[:, -1], dy[:, -1]], -1)
    # constant speed & course from the last AIS SOG/COG; fall back to last step if COG unknown
    v = sog[idx[:, H]] * KN * F * STEP_S
    sn, cn = s[idx[:, H]], c[idx[:, H]]
    has = (sn ** 2 + cn ** 2) > 0.25
    CV = np.where(has[:, None], np.stack([v * sn, v * cn], -1),
                  np.stack([sx[:, H - 1], sy[:, H - 1]], -1) * F)
    a0 = np.arctan2(dx[:, H] - dx[:, H - 3], dy[:, H] - dy[:, H - 3])   # last 3 min of history
    a1 = np.arctan2(dx[:, -1] - dx[:, -4], dy[:, -1] - dy[:, -4])       # last 3 min of horizon
    turn = np.abs((a1 - a0 + np.pi) % (2 * np.pi) - np.pi) > TURN_DEG * DEG
    return X[good], Y[good], CV[good], turn[good], grid[A][good]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("folder")
    ap.add_argument("--train-end", required=True)
    ap.add_argument("--val-end", required=True)
    ap.add_argument("--first-day")
    ap.add_argument("--last-day")
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)

    df, ndays = load(a.folder, a.first_day, a.last_day)
    p, fixes = passages(df, return_fixes=True)
    p, n_boundary = assign_split(p, a.train_end, a.val_end)
    del df

    cnt = p.pivot_table(index="MMSI", columns="split", values="pid", aggfunc="count",
                        fill_value=0).reindex(columns=["train", "val", "test"], fill_value=0)
    elig = cnt[(cnt.train >= 1) & (cnt.test >= 1)].copy()
    meta = p.groupby("MMSI")[["VesselType", "cls", "Length"]].first()
    elig = elig.join(meta)
    elig["type_group"] = elig.VesselType.map(type_group)
    elig["group"] = np.where(elig.train <= SPARSE_MAX_TRAIN_PASSAGES, "sparse", "rich")
    elig = elig.reset_index()
    elig.index.name = "client"
    cid = pd.Series(elig.index.values, index=elig.MMSI)

    p = p[p.MMSI.isin(cid.index)]
    split_of = dict(zip(p.pid, p.split.map({"train": 0, "val": 1, "test": 2})))
    fixes = fixes[fixes.pid.isin(split_of)]
    out = {k: [] for k in ["X", "Y", "CV", "turn", "t", "client", "split"]}
    for pid, g in fixes.groupby("pid", sort=False):
        r = resample(g)
        if r is None:
            continue
        X, Y, CV, turn, t = windows(*r)
        if len(X) == 0:
            continue
        n = len(X)
        out["X"].append(X); out["Y"].append(Y); out["CV"].append(CV)
        out["turn"].append(turn); out["t"].append(t)
        out["client"].append(np.full(n, cid[g.MMSI.iat[0]], np.int32))
        out["split"].append(np.full(n, split_of[pid], np.int8))
    arr = {k: np.concatenate(v) for k, v in out.items()}
    order = np.lexsort((arr["t"], arr["client"], arr["split"]))
    arr = {k: v[order] for k, v in arr.items()}
    for k in ["X", "Y", "CV"]:
        arr[k] = arr[k].astype(np.float32)

    for s, name in enumerate(["train", "val", "test"]):
        elig[f"win_{name}"] = np.bincount(arr["client"][arr["split"] == s], minlength=len(elig))
    # a vessel may lose all windows of a split to quality filters -> drop it and re-index clients
    keep = ((elig.win_train > 0) & (elig.win_test > 0)).values
    if not keep.all():
        print(f"dropping {int((~keep).sum())} vessels without train or test windows after QC")
        new_id = np.cumsum(keep) - 1
        rows = keep[arr["client"]]
        arr = {k: v[rows] for k, v in arr.items()}
        arr["client"] = new_id[arr["client"]].astype(np.int32)
        elig = elig[keep].reset_index(drop=True)
        elig.index.name = "client"
    np.savez(os.path.join(a.out, "windows.npz"), **arr)
    elig.to_csv(os.path.join(a.out, "vessels.csv"))
    print(f"{ndays} days | eligible vessels {len(elig)} "
          f"(sparse {int((elig.group == 'sparse').sum())}, rich {int((elig.group == 'rich').sum())}) | "
          f"windows train/val/test = {[int((arr['split'] == s).sum()) for s in range(3)]} | "
          f"turning share {arr['turn'].mean():.1%} | discarded boundary passages {n_boundary}")
    bad = np.mean(np.hypot(*(arr["Y"] - arr["CV"]).T))
    print(f"sanity: mean |Y-CV| over all windows = {bad:.1f} m (constant-velocity error)")


if __name__ == "__main__":
    main()
EOF_PREPROCESS_PY
cat > scripts/gpu_queue.sh <<'EOF_GPU_QUEUE_SH'
#!/usr/bin/env bash
# Dynamic job queue over all visible GPUs: each GPU takes the next job as soon as it is free.
# Usage: scripts/gpu_queue.sh jobs.txt logdir      (one line of train_fl.py arguments per job)
# Finished runs are skipped by train_fl.py itself, so the queue can simply be re-run after a crash.
set -uo pipefail
JOBS=${1:?jobs file}; LOGS=${2:?log dir}
cd "$(dirname "$0")/.."
mapfile -t L < <(grep -v '^\s*$' "$JOBS")
NGPU=$(nvidia-smi -L | wc -l)
mkdir -p "$LOGS"
CNT=$(mktemp); echo 0 > "$CNT"
echo "$(date +%T)  ${#L[@]} jobs on $NGPU GPUs"

next_job() {
  ( flock 9; n=$(cat "$CNT"); echo $((n + 1)) > "$CNT"; echo "$n" ) 9>"$CNT.lock"
}

worker() {
  local g=$1 i j log
  while true; do
    i=$(next_job)
    (( i < ${#L[@]} )) || break
    j=${L[$i]}
    log="$LOGS/$(echo "$j" | sed 's/--data [^ ]*//; s/--out [^ ]*//; s/--tuned [^ ]*//' | tr -cd 'A-Za-z0-9._-' | cut -c1-150).log"
    if CUDA_VISIBLE_DEVICES=$g .venv/bin/python scripts/train_fl.py $j > "$log" 2>&1; then
      echo "$(date +%T)  ok    [gpu$g] $j"
    else
      echo "$(date +%T)  FAIL  [gpu$g] $j   (log: $log)"
    fi
  done
}

for g in $(seq 0 $((NGPU - 1))); do worker "$g" & done
wait
rm -f "$CNT" "$CNT.lock"
echo "$(date +%T)  all jobs finished"
EOF_GPU_QUEUE_SH
cat > scripts/tune.sh <<'EOF_TUNE_SH'
#!/usr/bin/env bash
# Stage 1 - hyper-parameter selection on the VALIDATION split only (seed 0, never used later).
# Grid: lr in {3e-4, 1e-3, 3e-3} for pooled and local; lr x local steps K in {5, 10, 20} for
# FedAvg at full participation. The chosen values are frozen for every final run.
# Usage: scripts/tune.sh work/w8 [runs_tune]
set -uo pipefail
DATA=${1:?data folder}; OUT=${2:-runs_tune}
cd "$(dirname "$0")/.."
mkdir -p "$OUT"
J="$OUT/jobs.txt"; : > "$J"
for lr in 0.0003 0.001 0.003; do
  echo "--data $DATA --out $OUT --seed 0 --arm pooled --lr $lr --tag lr$lr" >> "$J"
  echo "--data $DATA --out $OUT --seed 0 --arm local  --lr $lr --tag lr$lr" >> "$J"
  for K in 5 10 20; do
    echo "--data $DATA --out $OUT --seed 0 --arm fedavg --frac 1.0 --lr $lr --local-steps $K --ft-rounds 0 --tag lr${lr}_K$K" >> "$J"
  done
done
scripts/gpu_queue.sh "$J" "$OUT/logs"
.venv/bin/python scripts/select_hparams.py "$OUT" --write "$DATA/tuned.json"
EOF_TUNE_SH
cat > scripts/run_all.sh <<'EOF_RUN_ALL_SH'
#!/usr/bin/env bash
# Stage 2 - final runs with frozen hyper-parameters, seeds 1..S.
# Arms: CV; local; pooled; FedAvg at 25/50/100 % participation (+FT personalised results);
#       FedAvg 100 % with equal client weights (ablation).
# Usage: scripts/run_all.sh work/w8 runs [seeds=5]      (needs work/w8/tuned.json from tune.sh)
set -uo pipefail
DATA=${1:?data folder}; RUNS=${2:?runs folder}; SEEDS=${3:-5}
cd "$(dirname "$0")/.."
TUNED="$DATA/tuned.json"
[[ -f "$TUNED" ]] || { echo "missing $TUNED - run scripts/tune.sh first" >&2; exit 1; }
mkdir -p "$RUNS"; cp "$TUNED" "$RUNS/tuned_used.json"
J="$RUNS/jobs.txt"
C="--data $DATA --out $RUNS --tuned $TUNED"
echo "$C --arm cv" > "$J"
for s in $(seq 1 "$SEEDS"); do      # slowest jobs first for better GPU packing
  echo "$C --arm fedavg --frac 0.25 --seed $s" >> "$J"
  echo "$C --arm fedavg --frac 0.5 --seed $s"  >> "$J"
  echo "$C --arm local --seed $s"              >> "$J"
done
for s in $(seq 1 "$SEEDS"); do
  echo "$C --arm fedavg --frac 1.0 --seed $s"           >> "$J"
  echo "$C --arm fedavg --frac 1.0 --uniform --seed $s" >> "$J"
  echo "$C --arm pooled --seed $s"                      >> "$J"
done
scripts/gpu_queue.sh "$J" "$RUNS/logs"
EOF_RUN_ALL_SH
chmod +x scripts/*.sh
command -v flock >/dev/null || sudo apt-get install -y -qq util-linux
.venv/bin/python -m py_compile scripts/fl_core.py scripts/train_fl.py scripts/test_fl.py scripts/select_hparams.py scripts/analyze.py
for f in scripts/gpu_queue.sh scripts/tune.sh scripts/run_all.sh; do bash -n "$f"; done
echo "=== update 3 installed ==="
