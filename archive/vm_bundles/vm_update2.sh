#!/usr/bin/env bash
# Update 2: low-speed motion group, equal-weight FedAvg ablation, type/sensitivity analysis.
set -e; cd ~/paper3
cat > scripts/train_fl.py <<'EOF_TRAIN_FL_PY'
"""Phase C: CV / Local / Pooled / FedAvg with one GRU architecture, vessel = client.

All clients of a round are trained *in parallel* on one GPU: every client's GRU weights are
stacked along a leading client dimension and run with batched matmuls. Adam is element-wise,
so each client's slice is updated independently - identical to looping over clients.

Usage (on the VM):
  .venv/bin/python scripts/train_fl.py --data work/w8 --arm fedavg --frac 0.25 --seed 1 --out runs
  arms: cv | local | pooled | fedavg
Outputs in runs/<arm>_f<frac>_s<seed>/: curve.csv, per_vessel_<sel>.csv, meta.json
  sel = "fixed"  : best validation checkpoint within --rounds rounds
        "equal"  : best validation checkpoint within --rounds/frac rounds (equal cumulative
                   client updates as 100 % participation; only differs for fedavg frac < 1)
"""
import argparse
import json
import math
import os
import time

import numpy as np
import pandas as pd
import torch

ap = argparse.ArgumentParser()
ap.add_argument("--data", required=True)
ap.add_argument("--arm", required=True, choices=["cv", "local", "pooled", "fedavg"])
ap.add_argument("--frac", type=float, default=1.0, help="fedavg participation fraction")
ap.add_argument("--seed", type=int, default=1)
ap.add_argument("--out", default="runs")
ap.add_argument("--hidden", type=int, default=64)
ap.add_argument("--rounds", type=int, default=300)
ap.add_argument("--local-steps", type=int, default=10, help="K optimizer steps per client per round")
ap.add_argument("--batch", type=int, default=64, help="per-client batch size")
ap.add_argument("--pooled-batch", type=int, default=1024)
ap.add_argument("--lr", type=float, default=1e-3)
ap.add_argument("--eval-every", type=int, default=10)
ap.add_argument("--no-residual", action="store_true",
                help="predict displacement directly instead of the residual over CV")
ap.add_argument("--uniform", action="store_true",
                help="fedavg: weight clients equally instead of by training-sample count")
args = ap.parse_args()
SLOW_KN = 3.0   # test windows with SOG <= 3 kn at "now" are reported as low-speed, not straight/turning

dev = torch.device("cuda" if torch.cuda.is_available() else "cpu")
torch.manual_seed(args.seed)
np.random.seed(args.seed)
gen = torch.Generator(device=dev).manual_seed(args.seed)
name = (f"{args.arm}_f{args.frac:g}{'_uni' if args.uniform else ''}_s{args.seed}"
        if args.arm == "fedavg" else f"{args.arm}_s{args.seed}")
if args.arm == "cv":
    name = "cv"
odir = os.path.join(args.out, name)
os.makedirs(odir, exist_ok=True)


# ----------------------------------------------------------------------------- data
class Data:
    def __init__(self, folder):
        d = np.load(os.path.join(folder, "windows.npz"))
        self.ves = pd.read_csv(os.path.join(folder, "vessels.csv"), index_col="client")
        X, Y, CV = d["X"], d["Y"], d["CV"]
        client, split, turn = d["client"].astype(np.int64), d["split"], d["turn"]
        self.N = len(self.ves)
        tr = split == 0
        self.xm = X[tr].reshape(-1, X.shape[-1]).mean(0)
        self.xs = X[tr].reshape(-1, X.shape[-1]).std(0) + 1e-6
        T = Y - CV if not args.no_residual else Y
        self.ym, self.ys = T[tr].mean(0), T[tr].std(0) + 1e-6
        t = lambda a, dt=torch.float32: torch.as_tensor(a, dtype=dt, device=dev)
        self.X = t((X - self.xm) / self.xs)
        self.T = t((T - self.ym) / self.ys)
        self.Y, self.CV = t(Y), t(CV)
        self.client = t(client, torch.long)
        # motion category: 0 straight, 1 turning, 2 low-speed (direction ill-defined)
        self.cat = t(np.where(X[:, -1, 2] <= SLOW_KN, 2, turn.astype(np.int64)), torch.long)
        self.start, self.count, self.rng = {}, {}, {}
        for s in range(3):
            lo, hi = np.searchsorted(split, s, "left"), np.searchsorted(split, s, "right")
            c = client[lo:hi]
            self.start[s] = t(lo + np.searchsorted(c, np.arange(self.N), "left"), torch.long)
            self.count[s] = t(np.bincount(c, minlength=self.N), torch.long)
            self.rng[s] = (int(lo), int(hi))
        assert (self.count[0] > 0).all() and (self.count[2] > 0).all()
        self.sparse = t((self.ves.group == "sparse").values, torch.bool)

    def sample(self, cl, B):
        st, ct = self.start[0][cl], self.count[0][cl]
        r = torch.rand(len(cl), B, generator=gen, device=dev)
        idx = st[:, None] + (r * ct[:, None]).long()
        return self.X[idx], self.T[idx]

    def sample_pooled(self, B):
        lo, hi = self.rng[0]
        idx = torch.randint(lo, hi, (1, B), generator=gen, device=dev)
        return self.X[idx], self.T[idx]

    def to_metres(self, pred, lo, hi):
        ym, ys = torch.as_tensor(self.ym, device=dev), torch.as_tensor(self.ys, device=dev)
        p = pred * ys + ym
        return p if args.no_residual else p + self.CV[lo:hi]


D = Data(args.data)
F_IN, H = D.X.shape[-1], args.hidden


# ----------------------------------------------------------------------------- model
def init_params(C):
    k = 1 / math.sqrt(H)
    shapes = {"W_ih": (F_IN, 3 * H), "W_hh": (H, 3 * H), "b_ih": (1, 3 * H), "b_hh": (1, 3 * H),
              "W_o": (H, 2), "b_o": (1, 2)}
    return {n: ((torch.rand((1,) + s, generator=gen, device=dev) * 2 - 1) * k).repeat(C, 1, 1)
            for n, s in shapes.items()}


N_PARAMS = sum(v[0].numel() for v in init_params(1).values())


def forward(p, x):
    """p: stacked params (C,...); x: (C,B,T,F) -> (C,B,2)."""
    C, B, T, _ = x.shape
    h = x.new_zeros(C, B, H)
    for i in range(T):
        gi = torch.baddbmm(p["b_ih"], x[:, :, i], p["W_ih"])
        gh = torch.baddbmm(p["b_hh"], h, p["W_hh"])
        ir, iz, inn = gi.chunk(3, -1)
        hr, hz, hn = gh.chunk(3, -1)
        r, z = torch.sigmoid(ir + hr), torch.sigmoid(iz + hz)
        h = (1 - z) * torch.tanh(inn + r * hn) + z * h
    return torch.baddbmm(p["b_o"], h, p["W_o"])


@torch.no_grad()
def predict(p, s, chunk=512, flat=65536):
    """Normalised predictions for every window of split s. p has C=1 (shared) or C=N (per client)."""
    lo, hi = D.rng[s]
    out = torch.empty(hi - lo, 2, device=dev)
    if p["W_ih"].shape[0] == 1:
        for a in range(lo, hi, flat):
            b = min(a + flat, hi)
            out[a - lo:b - lo] = forward(p, D.X[a:b][None])[0]
        return out
    st, ct = D.start[s], D.count[s]
    for j in range(0, int(ct.max()), chunk):
        act = torch.nonzero(ct > j).squeeze(1)
        pos = j + torch.arange(chunk, device=dev)
        valid = pos[None, :] < ct[act, None]
        idx = torch.where(valid, st[act, None] + pos[None, :], st[act, None])
        pa = {k: v[act] for k, v in p.items()}
        pr = forward(pa, D.X[idx])
        out[idx[valid] - lo] = pr[valid]
    return out


@torch.no_grad()
def evaluate(p, s, pred_m=None):
    """Per-vessel mean final displacement error [m] for split s (+ straight / turning / low-speed)."""
    lo, hi = D.rng[s]
    if pred_m is None:
        pred_m = D.to_metres(predict(p, s), lo, hi)
    err = torch.linalg.vector_norm(pred_m - D.Y[lo:hi], dim=1)
    cid, cat = D.client[lo:hi], D.cat[lo:hi]

    def per_client(mask):
        n = torch.bincount(cid[mask], minlength=D.N).double()
        e = torch.bincount(cid[mask], weights=err[mask].double(), minlength=D.N)
        return torch.where(n > 0, e / n.clamp(min=1), torch.full_like(e, float("nan"))), n

    res = [per_client(torch.ones_like(cat, dtype=torch.bool))] + [per_client(cat == k) for k in (0, 1, 2)]
    return [x.cpu().numpy() for pair in res for x in pair]   # fde,n, fs,ns, ft,nt, fl,nl


def summary(fde):
    sp = D.sparse.cpu().numpy()
    return (np.nanmean(fde), np.nanmean(fde[sp]) if sp.any() else np.nan,
            np.nanmean(fde[~sp]) if (~sp).any() else np.nan)


def save_per_vessel(p, sel, pred_m=None):
    fde, n, fs, ns, ft, nt, fl, nl = evaluate(p, 2, pred_m)
    df = D.ves[["MMSI", "group", "type_group", "train"]].copy()
    df["n_test"], df["fde"] = n, fde
    df["fde_straight"], df["fde_turning"], df["fde_slow"] = fs, ft, fl
    df["n_straight"], df["n_turning"], df["n_slow"] = ns, nt, nl
    df.to_csv(os.path.join(odir, f"per_vessel_{sel}.csv"))


meta = dict(vars(args), n_clients=D.N, n_params=N_PARAMS, device=str(dev),
            windows=[D.rng[s][1] - D.rng[s][0] for s in range(3)])

# ----------------------------------------------------------------------------- CV baseline
if args.arm == "cv":
    for s in (1, 2):
        lo, hi = D.rng[s]
        fde = evaluate(None, s, D.CV[lo:hi])[0]
        print(["", "val", "test"][s], "CV vessel-mean / sparse / rich [m]:",
              np.round(summary(fde), 1))
    lo, hi = D.rng[2]
    for sel in ("fixed", "equal"):
        save_per_vessel(None, sel, D.CV[lo:hi])
    json.dump(meta, open(os.path.join(odir, "meta.json"), "w"), indent=1)
    raise SystemExit

# ----------------------------------------------------------------------------- training
frac = args.frac if args.arm == "fedavg" else 1.0
m = max(1, round(frac * D.N))
total_rounds = math.ceil(args.rounds / frac)
K, B = args.local_steps, args.batch
ntrain = D.count[0].float()

if args.arm == "local":
    lp = {k: v.requires_grad_(True) for k, v in init_params(D.N).items()}
    opt = torch.optim.Adam(lp.values(), lr=args.lr)
elif args.arm == "pooled":
    lp = {k: v.requires_grad_(True) for k, v in init_params(1).items()}
    opt = torch.optim.Adam(lp.values(), lr=args.lr)
else:
    gp = init_params(1)

best = {"fixed": (np.inf, None, 0), "equal": (np.inf, None, 0)}
curve, updates, nbytes, t0 = [], 0, 0, time.time()
cpu_gen = torch.Generator().manual_seed(args.seed)

for rnd in range(1, total_rounds + 1):
    if args.arm == "fedavg":
        cl = torch.randperm(D.N, generator=cpu_gen)[:m].to(dev)
        p = {k: v.expand(m, *v.shape[1:]).clone().requires_grad_(True) for k, v in gp.items()}
        opt = torch.optim.Adam(p.values(), lr=args.lr)       # fresh local optimiser each round
        for _ in range(K):
            xb, yb = D.sample(cl, B)
            loss = ((forward(p, xb) - yb) ** 2).mean(dim=(1, 2)).sum()
            opt.zero_grad(set_to_none=True)
            loss.backward()
            opt.step()
        w = (torch.full((m,), 1.0 / m, device=dev) if args.uniform  # equal vessel weights
             else ntrain[cl] / ntrain[cl].sum())                     # FedAvg: weight by sample count
        gp = {k: (w.view(-1, 1, 1) * v.detach()).sum(0, keepdim=True) for k, v in p.items()}
        updates += m * K
        nbytes += 2 * m * N_PARAMS * 4                       # download + upload, float32
        model = gp
    else:
        for _ in range(K):
            if args.arm == "local":
                xb, yb = D.sample(torch.arange(D.N, device=dev), B)
                loss = ((forward(lp, xb) - yb) ** 2).mean(dim=(1, 2)).sum()
            else:
                xb, yb = D.sample_pooled(args.pooled_batch)
                loss = ((forward(lp, xb) - yb) ** 2).mean()
            opt.zero_grad(set_to_none=True)
            loss.backward()
            opt.step()
        updates += (D.N if args.arm == "local" else 1) * K
        model = {k: v.detach() for k, v in lp.items()}

    if rnd % args.eval_every == 0 or rnd == total_rounds:
        val = np.nanmean(evaluate(model, 1)[0]) if D.rng[1][1] > D.rng[1][0] else np.nan
        te, te_sp, te_ri = summary(evaluate(model, 2)[0])
        curve.append(dict(round=rnd, client_updates=updates, bytes=nbytes, val=val,
                          test=te, test_sparse=te_sp, test_rich=te_ri))
        for sel, limit in (("fixed", args.rounds), ("equal", total_rounds)):
            if rnd <= limit and val < best[sel][0]:
                best[sel] = (val, {k: v.clone() for k, v in model.items()}, rnd)
        print(f"[{name}] round {rnd}/{total_rounds} val {val:.1f} m  test {te:.1f} "
              f"(sparse {te_sp:.1f}, rich {te_ri:.1f})  {time.time() - t0:.0f}s", flush=True)

pd.DataFrame(curve).to_csv(os.path.join(odir, "curve.csv"), index=False)
for sel, (v, state, r) in best.items():
    save_per_vessel(state if state is not None else model, sel)
    meta[f"best_round_{sel}"], meta[f"best_val_{sel}"] = r, v
meta["seconds"] = time.time() - t0
json.dump(meta, open(os.path.join(odir, "meta.json"), "w"), indent=1, default=float)
print("saved", odir)
EOF_TRAIN_FL_PY
cat > scripts/analyze.py <<'EOF_ANALYZE_PY'
"""Phase D: vessel-equal paired analysis with vessel bootstrap.

Usage (on the VM):  .venv/bin/python scripts/analyze.py runs --out results/fl_summary.md
"""
import argparse
import glob
import json
import os
import re

import numpy as np
import pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("runs")
ap.add_argument("--out", default="results/fl_summary.md")
ap.add_argument("--boot", type=int, default=10000)
a = ap.parse_args()
rng = np.random.default_rng(0)


def cfg_of(d):
    b = os.path.basename(d)
    if b == "cv":
        return "CV", None
    m = re.match(r"(local|pooled)_s(\d+)$", b) or re.match(r"(fedavg_f[\d.]+(?:_uni)?)_s(\d+)$", b)
    if not m:
        return None, None
    return m.group(1).replace("_f", " ").replace("_uni", " uniform"), int(m.group(2))


def load(sel):
    rows = []
    for d in sorted(glob.glob(os.path.join(a.runs, "*"))):
        f = os.path.join(d, f"per_vessel_{sel}.csv")
        cfg, seed = cfg_of(d)
        if cfg is None or not os.path.exists(f):
            continue
        df = pd.read_csv(f)
        meta = json.load(open(os.path.join(d, "meta.json")))
        r = meta.get(f"best_round_{sel}")
        nbytes = np.nan
        if r and os.path.exists(os.path.join(d, "curve.csv")):
            c = pd.read_csv(os.path.join(d, "curve.csv"))
            nbytes = c.loc[c["round"] == r, "bytes"].squeeze() if (c["round"] == r).any() else np.nan
        df["cfg"], df["seed"], df["bytes"] = cfg, seed, nbytes
        rows.append(df)
    return pd.concat(rows, ignore_index=True)


def boot_ci(x):
    x = np.asarray(x, float)
    x = x[~np.isnan(x)]
    if len(x) < 2:
        return np.nan, np.nan, np.nan, len(x)
    bs = rng.choice(x, (a.boot, len(x)), replace=True).mean(1)
    return x.mean(), *np.percentile(bs, [2.5, 97.5]), len(x)


order = ["CV", "local", "pooled", "fedavg 0.25", "fedavg 0.5", "fedavg 1", "fedavg 1 uniform"]
PLEASURE = "sailing/pleasure"


def paired_table(wide, cfgs, ref, sp, title):
    rows = ["", f"### {title}", "",
            "| method | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |",
            "|---|---|---|---|---|---|"]
    for c in cfgs:
        if c == ref:
            continue
        d = wide[c] - wide[ref]
        for g, mask in (("sparse", sp), ("rich", ~sp), ("all", sp | ~sp)):
            mu, lo, hi, n = boot_ci(d[mask])
            rows.append(f"| {c} | {g} | {mu:+.1f} | [{lo:+.1f}, {hi:+.1f}] | {n} | {(d[mask] < 0).mean():.0%} |")
    return rows
out = ["# Federated vs local 5-min displacement forecasting - NY Harbor AIS", ""]
for sel, title in (("fixed", "Fixed number of rounds"), ("equal", "Equal cumulative client updates")):
    df = load(sel)
    cfgs = [c for c in order if c in df.cfg.unique()]
    per = df.groupby(["cfg", "client"]).agg(fde=("fde", "mean"), fs=("fde_straight", "mean"),
                                           ft=("fde_turning", "mean"), fl=("fde_slow", "mean")).reset_index()
    info = df.drop_duplicates("client").set_index("client")[["group", "type_group", "train"]]
    wide = per.pivot(index="client", columns="cfg", values="fde").join(info)
    sp = wide.group == "sparse"

    out += [f"## {title}", "",
            f"Vessels: {len(wide)} (sparse {int(sp.sum())}, rich {int((~sp).sum())}). "
            "Errors are final displacement errors at +5 min in metres, each vessel weighted equally "
            "(per-vessel mean over test windows, averaged over seeds).", "",
            "### Error by method", "",
            "Motion groups use test windows only: low-speed = SOG <= 3 kn at forecast time; "
            "otherwise turning = course change > 30 deg between 3-min chords.", "",
            "| method | all | sparse | rich | straight | turning | low-speed | seed SD (all) | MB exchanged |",
            "|---|---|---|---|---|---|---|---|---|"]
    for c in cfgs:
        pc = per[per.cfg == c].set_index("client")
        seed_means = df[df.cfg == c].groupby("seed").fde.mean()
        mb = df[df.cfg == c].groupby("seed").bytes.first().mean() / 1e6
        out.append(f"| {c} | {pc.fde.mean():.1f} | {pc.fde[sp].mean():.1f} | {pc.fde[~sp].mean():.1f} | "
                   f"{pc.fs.mean():.1f} | {pc.ft.mean():.1f} | {pc.fl.mean():.1f} | "
                   f"{seed_means.std() if len(seed_means) > 1 else float('nan'):.2f} | "
                   f"{'' if np.isnan(mb) else f'{mb:.1f}'} |")

    for ref in ("local", "CV"):
        if ref in wide:
            out += paired_table(wide, cfgs, ref, sp, f"Paired difference vs {ref} "
                                f"(negative = better than {ref}); 95 % CI by vessel bootstrap")

    if "local" in wide:
        # sensitivity: sparse group is mostly pleasure craft -> repeat without them
        np_mask = (wide.type_group != PLEASURE).values
        w2 = wide[np_mask]
        out += paired_table(w2, cfgs, "local", (w2.group == "sparse"),
                            f"Sensitivity: paired difference vs local excluding {PLEASURE} "
                            f"({int(np_mask.sum())} vessels)")
        # by vessel type: mean paired difference vs local (vessels)
        out += ["", "### Mean paired difference vs local by vessel type [m] (n vessels)", "",
                "| type | " + " | ".join(c for c in cfgs if c != "local") + " |",
                "|---|" + "---|" * (len(cfgs) - 1)]
        for tg, wt in wide.groupby("type_group"):
            cells = []
            for c in cfgs:
                if c == "local":
                    continue
                d = (wt[c] - wt["local"]).dropna()
                cells.append(f"{d.mean():+.1f} ({len(d)})" if len(d) else "")
            out.append(f"| {tg} | " + " | ".join(cells) + " |")
    out.append("")

os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
open(a.out, "w").write("\n".join(out) + "\n")
print("\n".join(out))
EOF_ANALYZE_PY
cat > scripts/run_all.sh <<'EOF_RUN_ALL_SH'
#!/usr/bin/env bash
# Run every arm x participation x seed, spread over all visible GPUs (one queue per GPU).
# Usage: scripts/run_all.sh work/w8 runs [seeds=5] [extra train_fl.py args...]
set -uo pipefail
DATA=${1:?data folder}; RUNS=${2:?runs folder}; SEEDS=${3:-5}; shift 3 2>/dev/null || shift $#
EXTRA=("$@")
cd "$(dirname "$0")/.."
NGPU=$(nvidia-smi -L | wc -l)
mkdir -p "$RUNS/logs"

jobs=("--arm cv")
for s in $(seq 1 "$SEEDS"); do
  jobs+=("--arm local --seed $s" "--arm pooled --seed $s")
  for f in 0.25 0.5 1.0; do jobs+=("--arm fedavg --frac $f --seed $s"); done
  jobs+=("--arm fedavg --frac 1.0 --uniform --seed $s")   # equal vessel weights (ablation)
done
echo "${#jobs[@]} jobs on $NGPU GPUs"

for g in $(seq 0 $((NGPU - 1))); do
  (
    for i in "${!jobs[@]}"; do
      (( i % NGPU == g )) || continue
      j=${jobs[$i]}
      log="$RUNS/logs/$(echo "$j" | tr -d ' -' ).log"
      CUDA_VISIBLE_DEVICES=$g .venv/bin/python scripts/train_fl.py --data "$DATA" --out "$RUNS" $j "${EXTRA[@]}" \
        > "$log" 2>&1 && echo "ok   [gpu$g] $j" || echo "FAIL [gpu$g] $j  (see $log)"
    done
  ) &
done
wait
echo "all jobs finished"
EOF_RUN_ALL_SH
chmod +x scripts/*.sh
.venv/bin/python -m py_compile scripts/train_fl.py scripts/analyze.py && bash -n scripts/run_all.sh
echo "=== update 2 installed ==="
