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
