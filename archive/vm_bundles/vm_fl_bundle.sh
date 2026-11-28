#!/usr/bin/env bash
# FL bundle for the VM: writes/updates scripts in ~/paper3/scripts and checks torch + CUDA.
set -e; mkdir -p ~/paper3/scripts; cd ~/paper3
cat > scripts/cohort_audit.py <<'EOF_COHORT_AUDIT_PY'
"""Cohort audit for Idea 1 (vessel-level federated 5-min trajectory forecasting).

Reads the NYH-filtered NOAA AIS daily files and answers the go/no-go question in
the feasibility study: how many distinct vessels, independent passages and
eligible 15-minute windows (10 min history + 5 min horizon) fall into each
chronological split, and how many vessels form the sparse subgroup.

Usage:
  .venv/bin/python scripts/cohort_audit.py data/ais_nyh_2023 \
      --train-end 2023-06-14 --val-end 2023-06-16 --out results/audit_pilot
Split rule: train = days <= train-end, val = (train-end, val-end], test = later.
A passage is assigned to the split containing its whole time span; passages that
cross a split boundary are discarded (as the study prescribes).
"""
import argparse
import glob
import os

import numpy as np
import pandas as pd

# ---- prespecified definitions (change here, not ad hoc) --------------------
MAX_GAP_S = 150          # consecutive fixes further apart than this break a segment
MOVING_SOG = 1.0         # kn; a fix counts as underway at or above this speed
STOP_RUN_S = 600         # >= 10 min continuously below MOVING_SOG ends a passage
HIST_MIN, HOR_MIN = 10, 5
WINDOW_S = (HIST_MIN + HOR_MIN) * 60
WINDOW_STRIDE_S = 60     # windows start every minute (overlapping)
SPARSE_MAX_TRAIN_PASSAGES = 3   # sparse client: 1..3 eligible training passages

TYPE_GROUPS = [
    ((30, 30), "fishing"), ((31, 32), "towing"), ((52, 52), "tug"),
    ((33, 35), "dredge/dive/military"), ((36, 37), "sailing/pleasure"),
    ((40, 49), "high-speed craft"), ((50, 59), "special craft"),
    ((60, 69), "passenger/ferry"), ((70, 79), "cargo"), ((80, 89), "tanker"),
]


def type_group(t):
    if pd.isna(t):
        return "unknown"
    t = int(t)
    for (lo, hi), name in TYPE_GROUPS:
        if lo <= t <= hi:
            return name
    return "other"


def load(folder, first_day=None, last_day=None):
    files = sorted(glob.glob(os.path.join(folder, "AIS_NYH_*.csv.gz")))
    day = lambda f: os.path.basename(f)[8:18].replace("_", "-")   # AIS_NYH_YYYY_MM_DD
    files = [f for f in files if (not first_day or day(f) >= first_day)
             and (not last_day or day(f) <= last_day)]
    if not files:
        raise SystemExit(f"no AIS_NYH_*.csv.gz in {folder}")
    cols = ["MMSI", "BaseDateTime", "LAT", "LON", "SOG", "COG",
            "VesselType", "Length", "TransceiverClass"]
    df = pd.concat((pd.read_csv(f, usecols=cols) for f in files), ignore_index=True)
    df["t"] = pd.to_datetime(df["BaseDateTime"], utc=True)
    df = df.drop(columns="BaseDateTime")
    # valid ship MMSIs (MID 201-775), drop base stations / AtoN / SAR
    df = df[(df.MMSI >= 201_000_000) & (df.MMSI <= 775_999_999)]
    df = df.sort_values(["MMSI", "t"]).drop_duplicates(["MMSI", "t"])
    print(f"loaded {len(files)} days, {len(df):,} fixes, {df.MMSI.nunique():,} MMSIs")
    return df, len(files)


def passages(df, return_fixes=False):
    """Split each vessel's track into underway passages without long gaps."""
    df = df.copy()
    dt = df.groupby("MMSI")["t"].diff().dt.total_seconds()
    moving = df.SOG >= MOVING_SOG
    df["moving"] = moving
    # a passage = maximal run of moving fixes with no gap > MAX_GAP_S.
    # short slow-downs (< STOP_RUN_S) are bridged; we mark breaks then fill.
    new_vessel = df.MMSI.ne(df.MMSI.shift())
    gap_break = dt.isna() | (dt > MAX_GAP_S)
    # identify stop runs of slow fixes lasting >= STOP_RUN_S
    run_id = (new_vessel | gap_break | moving.ne(moving.shift())).cumsum()
    rg = df.groupby(run_id)["t"]
    run_dur = (rg.transform("max") - rg.transform("min")).dt.total_seconds()
    long_stop = (~moving) & (run_dur >= STOP_RUN_S)
    breaker = new_vessel | gap_break | long_stop | long_stop.shift(fill_value=False)
    df["pid"] = breaker.cumsum()
    df = df[~long_stop]
    g = df.groupby("pid")
    p = g.agg(MMSI=("MMSI", "first"), start=("t", "min"), end=("t", "max"),
              n=("t", "size"), moving_frac=("moving", "mean"),
              VesselType=("VesselType", "first"), Length=("Length", "max"),
              cls=("TransceiverClass", "first"))
    p["dur_s"] = (p.end - p.start).dt.total_seconds()
    p = p[(p.dur_s >= WINDOW_S) & (p.moving_frac >= 0.5)]
    # window count: fixes are ~1/min, gaps <= MAX_GAP_S, so approximate by duration
    p["windows"] = ((p.dur_s - WINDOW_S) // WINDOW_STRIDE_S + 1).astype(int)
    p = p.reset_index()
    if return_fixes:
        return p, df[df.pid.isin(p.pid)]
    return p


def assign_split(p, train_end, val_end):
    te = pd.Timestamp(train_end, tz="UTC") + pd.Timedelta(days=1)
    ve = pd.Timestamp(val_end, tz="UTC") + pd.Timedelta(days=1)
    split = np.select(
        [p.end < te, (p.start >= te) & (p.end < ve), p.start >= ve],
        ["train", "val", "test"], default="boundary")
    p = p.assign(split=split)
    return p[p.split != "boundary"], int((split == "boundary").sum())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("folder")
    ap.add_argument("--train-end", required=True)
    ap.add_argument("--val-end", required=True)
    ap.add_argument("--out", default="results/audit")
    ap.add_argument("--first-day", help="YYYY-MM-DD; ignore files before this day")
    ap.add_argument("--last-day", help="YYYY-MM-DD; ignore files after this day")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)

    df, ndays = load(a.folder, a.first_day, a.last_day)
    p = passages(df)
    p, n_boundary = assign_split(p, a.train_end, a.val_end)
    p["type_group"] = p.VesselType.map(type_group)
    p.to_csv(os.path.join(a.out, "passages.csv"), index=False)

    v = (p.pivot_table(index="MMSI", columns="split", values="pid", aggfunc="count", fill_value=0)
           .reindex(columns=["train", "val", "test"], fill_value=0))
    w = (p.pivot_table(index="MMSI", columns="split", values="windows", aggfunc="sum", fill_value=0)
           .reindex(columns=["train", "val", "test"], fill_value=0).add_prefix("win_"))
    v = v.join(w).join(p.groupby("MMSI")[["type_group", "cls"]].first())
    v["eligible"] = (v.train >= 1) & (v.test >= 1)
    v["group"] = np.where(~v.eligible, "ineligible",
                  np.where(v.train <= SPARSE_MAX_TRAIN_PASSAGES, "sparse", "rich"))
    v.to_csv(os.path.join(a.out, "vessels.csv"))

    lines = [f"# Cohort audit ({ndays} days; train <= {a.train_end}, val <= {a.val_end}, test after)", ""]
    lines += [f"- Passages (>= {HIST_MIN + HOR_MIN} min underway, gaps <= {MAX_GAP_S}s): {len(p):,} "
              f"(+{n_boundary} discarded for crossing a split boundary)",
              f"- Vessels with any passage: {len(v):,}",
              f"- **Eligible vessels (>=1 train and >=1 test passage): {int(v.eligible.sum())}** "
              f"-> sparse (1-{SPARSE_MAX_TRAIN_PASSAGES} train passages): {int((v.group == 'sparse').sum())}, "
              f"rich: {int((v.group == 'rich').sum())}", ""]
    tab = p.groupby("split").agg(vessels=("MMSI", "nunique"), passages=("pid", "count"),
                                 windows=("windows", "sum")).reindex(["train", "val", "test"])
    lines += ["## Per split", "", tab.to_markdown(), ""]
    el = v[v.eligible]
    by_type = el.groupby(["type_group", "group"]).size().unstack(fill_value=0)
    lines += ["## Eligible vessels by type and group", "", by_type.to_markdown(), ""]
    lines += ["## Training-passage count distribution (eligible vessels)", "",
              el.train.describe().round(1).to_frame("train passages").to_markdown(), ""]
    top = el.win_train.sort_values(ascending=False)
    share = top.head(10).sum() / max(top.sum(), 1)
    lines += [f"- Share of training windows held by top-10 vessels: {share:.0%} "
              "(high share = ferry case study rather than fleet-wide result)"]
    txt = "\n".join(lines)
    open(os.path.join(a.out, "summary.md"), "w").write(txt + "\n")
    print(txt)


if __name__ == "__main__":
    main()
EOF_COHORT_AUDIT_PY
cat > scripts/preprocess.py <<'EOF_PREPROCESS_PY'
"""Phase B: turn NYH AIS fixes into 15-min windows (10 min history + 5 min target).

Output: <out>/windows.npz and <out>/vessels.csv
  X     (N,10,5) float32  per-minute step dx,dy [m], SOG [kn], sin COG, cos COG
  Y     (N,2)    float32  displacement after 5 min [m] (east, north), local tangent frame
  CV    (N,2)    float32  constant speed/course prediction of Y [m]
  client(N,) int32        vessel index (row in vessels.csv), eligible vessels only
  split (N,) int8         0 train, 1 val, 2 test (whole passages, chronological)
  turn  (N,) bool         heading change > TURN_DEG between last history step and last target step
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
TURN_DEG = 20.0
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
    a0 = np.arctan2(sx[:, H - 1], sy[:, H - 1])
    a1 = np.arctan2(sx[:, -1], sy[:, -1])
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
args = ap.parse_args()

dev = torch.device("cuda" if torch.cuda.is_available() else "cpu")
torch.manual_seed(args.seed)
np.random.seed(args.seed)
gen = torch.Generator(device=dev).manual_seed(args.seed)
name = f"{args.arm}_f{args.frac:g}_s{args.seed}" if args.arm == "fedavg" else f"{args.arm}_s{args.seed}"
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
        self.client, self.turn = t(client, torch.long), t(turn, torch.bool)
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
    """Per-vessel mean final displacement error [m] for split s (+ straight / turning)."""
    lo, hi = D.rng[s]
    if pred_m is None:
        pred_m = D.to_metres(predict(p, s), lo, hi)
    err = torch.linalg.vector_norm(pred_m - D.Y[lo:hi], dim=1)
    cid, tn = D.client[lo:hi], D.turn[lo:hi]

    def per_client(mask):
        n = torch.bincount(cid[mask], minlength=D.N).double()
        e = torch.bincount(cid[mask], weights=err[mask].double(), minlength=D.N)
        return torch.where(n > 0, e / n.clamp(min=1), torch.full_like(e, float("nan"))), n

    allm = torch.ones_like(tn)
    fde, n = per_client(allm)
    fs, ns = per_client(~tn)
    ft, nt = per_client(tn)
    return fde.cpu().numpy(), n.cpu().numpy(), fs.cpu().numpy(), ft.cpu().numpy(), nt.cpu().numpy()


def summary(fde):
    sp = D.sparse.cpu().numpy()
    return (np.nanmean(fde), np.nanmean(fde[sp]) if sp.any() else np.nan,
            np.nanmean(fde[~sp]) if (~sp).any() else np.nan)


def save_per_vessel(p, sel, pred_m=None):
    fde, n, fs, ft, nt = evaluate(p, 2, pred_m)
    df = D.ves[["MMSI", "group", "type_group", "train"]].copy()
    df["n_test"], df["fde"], df["fde_straight"], df["fde_turning"], df["n_turning"] = n, fde, fs, ft, nt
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
        w = ntrain[cl] / ntrain[cl].sum()                    # FedAvg: weight by local sample count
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
    m = re.match(r"(local|pooled)_s(\d+)$", b) or re.match(r"(fedavg_f[\d.]+)_s(\d+)$", b)
    return (m.group(1).replace("_f", " ") if m else None), (int(m.group(2)) if m else None)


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


order = ["CV", "local", "pooled", "fedavg 0.25", "fedavg 0.5", "fedavg 1"]
out = ["# Federated vs local 5-min displacement forecasting - NY Harbor AIS", ""]
for sel, title in (("fixed", "Fixed number of rounds"), ("equal", "Equal cumulative client updates")):
    df = load(sel)
    cfgs = [c for c in order if c in df.cfg.unique()]
    per = df.groupby(["cfg", "client"]).agg(fde=("fde", "mean"), fs=("fde_straight", "mean"),
                                           ft=("fde_turning", "mean")).reset_index()
    info = df.drop_duplicates("client").set_index("client")[["group", "type_group", "train"]]
    wide = per.pivot(index="client", columns="cfg", values="fde").join(info)
    sp = wide.group == "sparse"

    out += [f"## {title}", "",
            f"Vessels: {len(wide)} (sparse {int(sp.sum())}, rich {int((~sp).sum())}). "
            "Errors are final displacement errors at +5 min in metres, each vessel weighted equally "
            "(per-vessel mean over test windows, averaged over seeds).", "",
            "### Error by method", "",
            "| method | all | sparse | rich | straight | turning | seed SD (all) | MB exchanged |",
            "|---|---|---|---|---|---|---|---|"]
    for c in cfgs:
        pc = per[per.cfg == c].set_index("client")
        seed_means = df[df.cfg == c].groupby("seed").fde.mean()
        mb = df[df.cfg == c].groupby("seed").bytes.first().mean() / 1e6
        out.append(f"| {c} | {pc.fde.mean():.1f} | {pc.fde[sp].mean():.1f} | {pc.fde[~sp].mean():.1f} | "
                   f"{pc.fs.mean():.1f} | {pc.ft.mean():.1f} | "
                   f"{seed_means.std() if len(seed_means) > 1 else float('nan'):.2f} | "
                   f"{'' if np.isnan(mb) else f'{mb:.1f}'} |")

    for ref in ("local", "CV"):
        if ref not in wide:
            continue
        out += ["", f"### Paired difference vs {ref} (negative = better than {ref}); 95 % CI by vessel bootstrap",
                "", "| method | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |",
                "|---|---|---|---|---|---|"]
        for c in cfgs:
            if c == ref:
                continue
            d = wide[c] - wide[ref]
            for g, mask in (("sparse", sp), ("rich", ~sp), ("all", sp | ~sp)):
                mu, lo, hi, n = boot_ci(d[mask])
                share = (d[mask] < 0).mean()
                out.append(f"| {c} | {g} | {mu:+.1f} | [{lo:+.1f}, {hi:+.1f}] | {n} | {share:.0%} |")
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
.venv/bin/python -c "import torch" 2>/dev/null || .venv/bin/pip install -q torch
.venv/bin/python -m py_compile scripts/cohort_audit.py scripts/preprocess.py scripts/train_fl.py scripts/analyze.py
.venv/bin/python -c "import torch; print('torch', torch.__version__, '| CUDA:', torch.cuda.is_available(), '| GPUs:', torch.cuda.device_count())"
echo "=== FL bundle installed ==="
