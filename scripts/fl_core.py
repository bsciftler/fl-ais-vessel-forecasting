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
KN_MS = 0.514444
HORIZON_S = 300.0
CTRV_CHORD_S = 180.0                    # two non-overlapping 3-min chords
CTRV_MIN_CHORD_M = 50.0
CTRV_MAX_RATE = np.deg2rad(1.0)         # rad/s
PHYSICS = ("cv", "ctrv", "linfit")


# ============================================================================ physics baselines
def physics_baseline(X, CV, kind):
    """Training-free displacement forecasts [m, east/north] from the raw (geographic) history.

    Definitions fixed in DECISION_LOG D-25 before they were computed on any data.
    X: (N, 10, 5) per-minute steps (east, north), SOG [kn], sin/cos COG at each step end.
    cv     : the stored constant speed/course forecast (preprocess.py).
    ctrv   : constant turn rate and velocity; turn rate from the last two 3-min track chords;
             falls back to CV when COG is unknown, SOG <= 3 kn or a chord is < 50 m; |rate| <= 1 deg/s.
    linfit : least-squares velocity through the last 4 positions (3 min) x 5 min."""
    CV = np.asarray(CV, np.float64)
    if kind == "cv":
        return CV.astype(np.float32)
    st = np.asarray(X[:, :, :2], np.float64)
    if kind == "linfit":
        return (1.5 * st[:, -3] + 2.0 * st[:, -2] + 1.5 * st[:, -1]).astype(np.float32)
    if kind != "ctrv":
        raise ValueError(f"unknown baseline {kind}")
    c1, c2 = st[:, -6:-3].sum(1), st[:, -3:].sum(1)
    h1, h2 = np.arctan2(c1[:, 0], c1[:, 1]), np.arctan2(c2[:, 0], c2[:, 1])
    w = ((h2 - h1 + np.pi) % (2 * np.pi) - np.pi) / CTRV_CHORD_S
    sog = np.asarray(X[:, -1, 2], np.float64)
    sn, cs = np.asarray(X[:, -1, 3], np.float64), np.asarray(X[:, -1, 4], np.float64)
    mag = np.hypot(sn, cs)
    ok = ((mag ** 2 > 0.25) & (sog > SLOW_KN)
          & (np.hypot(c1[:, 0], c1[:, 1]) >= CTRV_MIN_CHORD_M) & (np.hypot(c2[:, 0], c2[:, 1]) >= CTRV_MIN_CHORD_M))
    w = np.clip(np.where(ok, w, 0.0), -CTRV_MAX_RATE, CTRV_MAX_RATE)
    turning = ok & (np.abs(w) > 1e-9)
    ws = np.where(turning, w, 1.0)
    v = sog * KN_MS * mag                                 # same speed scaling as CV
    chi = np.arctan2(sn, cs)
    e = v / ws * (np.cos(chi) - np.cos(chi + ws * HORIZON_S))
    n = v / ws * (np.sin(chi + ws * HORIZON_S) - np.sin(chi))
    return np.where(turning[:, None], np.stack([e, n], -1), CV).astype(np.float32)


# ============================================================================ data
def course_frame(X, Y, CV, extra=None):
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
    if extra is not None:                                   # other (N, 2) forecasts, same rotation
        return X, rot(Y, s, c), rot(CV, s, c), [rot(e, s, c) for e in extra]
    return X, rot(Y, s, c), rot(CV, s, c)


class Data:
    """All windows on the GPU, normalised with training-split statistics."""

    def __init__(self, arrays, ves, device, rotate=True, residual=True, baselines=()):
        X = np.array(arrays["X"], dtype=np.float32)
        Y = np.array(arrays["Y"], dtype=np.float32)
        CV = np.array(arrays["CV"], dtype=np.float32)
        extra = [physics_baseline(X, CV, b) for b in baselines]   # before rotation (geographic X)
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
            X, Y, CV, extra = course_frame(X, Y, CV, extra)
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
        self.base = {"cv": self.CV, **{b: t(e) for b, e in zip(baselines, extra)}}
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
def errors(D, p, s, base="cv"):
    """Final displacement error [m] per window of split s; p=None -> physics baseline `base`."""
    lo, hi = D.rng[s]
    pred = D.base[base][lo:hi] if p is None else D.to_metres(predict(D, p, s), lo, hi)
    return torch.linalg.vector_norm(pred - D.Y[lo:hi], dim=1)


def per_client_mean(D, s, err, mask=None):
    lo, hi = D.rng[s]
    cid = D.client[lo:hi]
    if mask is not None:
        cid, err = cid[mask], err[mask]
    n = torch.bincount(cid, minlength=D.N).double()
    tot = torch.bincount(cid, weights=err.double(), minlength=D.N)
    return torch.where(n > 0, tot / n.clamp(min=1), torch.full_like(tot, float("nan")))


def val_errors(D, p, base="cv"):
    return per_client_mean(D, 1, errors(D, p, 1, base))


def val_score(D, per_client):
    """Selection criterion: vessel-equal mean validation error over vessels with val windows."""
    x = per_client[D.has_val]
    return float(torch.nanmean(x)) if x.numel() else float("nan")


@torch.no_grad()
def test_table(D, p, base="cv"):
    lo, hi = D.rng[2]
    err, cat, cid = errors(D, p, 2, base), D.cat[lo:hi], D.client[lo:hi]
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
