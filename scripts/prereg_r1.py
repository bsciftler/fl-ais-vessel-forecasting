"""Pre-registered confirmatory analysis of replication R1 (PREREGISTRATION_R1.md).

Frozen together with the pre-registration (git tag prereg-r1) before any replication data existed.
Run on the original study only as a code check (labelled as such in its output).

Physics reference P: whichever of CV / CTRV / linear fit has the lowest vessel-equal VALIDATION error
(validation vessels only), chosen before any test number is read.
Hypotheses (per-vessel test error averaged over seeds 1-5; fixed-round selection; paired by vessel):
  H1  FedAvg 25 % (sample-count weights) - P   < 0   sparse vessels, vessel-equal
  H2  FedAvg 100 % uniform weights       - P   < 0   sparse vessels, vessel-equal
  H3  FedAvg 100 % uniform - FedAvg 100 %      > 0   all vessels, window-weighted (each forecast equal)
  H4  FedAvg 25 % + FT     - Local             < 0   all vessels, vessel-equal
Decision: supported if the 95 % vessel-bootstrap percentile interval (10,000 resamples, seed 0) lies
entirely on the predicted side of 0. Also reported: one-sided bootstrap p = (#resamples on the wrong
side of 0, inclusive, + 1) / (B + 1), and Holm-adjusted p over H1-H4 at family-wise alpha = 0.025.
Secondary (descriptive): the same contrasts with equal-update selection.

Usage: .venv/bin/python scripts/prereg_r1.py runs/nyh_2023_rep --out results/replication/prereg_r1.md
"""
import argparse
import glob
import json
import os

import numpy as np
import pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("runs")
ap.add_argument("--out", required=True)
ap.add_argument("--boot", type=int, default=10000)
ap.add_argument("--note", default="", help="text printed under the title (e.g. 'code check on the original study')")
a = ap.parse_args()
PHYS = {"cv": "CV", "ctrv": "CTRV", "linfit": "linear fit"}
ALPHA_FW = 0.025


def load(sel):
    rows, val = [], {}
    for mp in sorted(glob.glob(os.path.join(a.runs, "*", "meta.json"))):
        m = json.load(open(mp))
        if not m.get("done") or m.get("tag"):
            continue
        if m["arm"] in PHYS:
            val[m["label"]] = m.get("baseline_val", m.get("cv_val"))
        d = os.path.dirname(mp)
        for suffix, label in (("", m["label"]), ("_ft", m["label"] + " +FT")):
            f = os.path.join(d, f"per_vessel_{sel}{suffix}.csv")
            if os.path.exists(f):
                df = pd.read_csv(f)
                df["cfg"], df["seed"] = label, (m["seed"] if m["arm"] not in PHYS else 0)
                rows.append(df)
    df = pd.concat(rows, ignore_index=True)
    seeds = df.groupby("cfg").seed.nunique()
    W = df.groupby(["client", "cfg"]).fde.mean().unstack("cfg")
    info = df.drop_duplicates("client").set_index("client")[["group", "type_group", "n_test"]]
    return W.join(info), seeds, val


def test(d, w, direction, rng):
    d, w = np.asarray(d, float), np.asarray(w, float)
    ok = ~np.isnan(d)
    d, w = d[ok], w[ok]
    n = len(d)
    bs = []
    for s in range(0, a.boot, 1000):
        idx = rng.integers(0, n, (min(1000, a.boot - s), n))
        bs.append((w[idx] * d[idx]).sum(1) / w[idx].sum(1))
    bs = np.concatenate(bs)
    est = (w * d).sum() / w.sum()
    lo, hi = np.percentile(bs, [2.5, 97.5])
    if direction == "<":
        p, supported = (np.sum(bs >= 0) + 1) / (len(bs) + 1), hi < 0
    else:
        p, supported = (np.sum(bs <= 0) + 1) / (len(bs) + 1), lo > 0
    return est, lo, hi, p, bool(supported), n


def holm(ps):
    order = np.argsort(ps)
    adj, run = np.empty(len(ps)), 0.0
    for rank, i in enumerate(order):
        run = max(run, min(1.0, (len(ps) - rank) * ps[i]))
        adj[i] = run
    return adj


out = ["# Pre-registered analysis of replication R1", ""]
if a.note:
    out += [f"**{a.note}**", ""]
out += [f"Runs: `{a.runs}`. Bootstrap: {a.boot:,} vessel resamples, seed 0. Decision: 95 % CI on the predicted "
        f"side of 0. Holm adjustment over H1-H4, family-wise alpha = {ALPHA_FW} (one-sided).", ""]
summary = {}
for sel, title in (("fixed", "Primary: fixed-round selection"), ("equal", "Secondary: equal cumulative client updates")):
    rng = np.random.default_rng(0)
    W, seeds, val = load(sel)
    P = min((v, k) for k, v in val.items() if v is not None)[1]
    sp, allv = W.group == "sparse", W.group.notna()
    H = [("H1", "fedavg 0.25", P, sp, "sparse", False, "<"),
         ("H2", "fedavg 1 uniform", P, sp, "sparse", False, "<"),
         ("H3", "fedavg 1 uniform", "fedavg 1", allv, "all", True, ">"),
         ("H4", "fedavg 0.25 +FT", "local", allv, "all", False, "<")]
    res = []
    for hid, arm, ref, mask, grp, weighted, direc in H:
        d = (W[arm] - W[ref])[mask]
        w = W.n_test[mask] if weighted else np.ones(int(mask.sum()))
        res.append((hid, arm, ref, grp, "window-weighted" if weighted else "vessel-equal", direc, *test(d, w, direc, rng)))
    adj = holm(np.array([r[9] for r in res]))
    out += [f"## {title}", "",
            "Physics reference chosen on validation (vessel-equal validation error, metres): "
            + ", ".join(f"{k} {v:.1f}" for k, v in sorted(val.items(), key=lambda kv: kv[1])) + f" -> **P = {P}**", "",
            f"Vessels: {len(W)} (sparse {int(sp.sum())}, rich {int((~sp).sum())}). Seeds per arm: "
            + ", ".join(f"{k} {int(v)}" for k, v in seeds.items()), "",
            "| | contrast | group | weighting | predicted | estimate [m] | 95 % CI | one-sided p | Holm p | outcome |",
            "|---|---|---|---|---|---|---|---|---|---|"]
    for r, ap_ in zip(res, adj):
        hid, arm, ref, grp, wt, direc, est, lo, hi, p, sup, n = r
        out.append(f"| {hid} | {arm} - {ref} | {grp} ({n}) | {wt} | {direc} 0 | {est:+.1f} | [{lo:+.1f}, {hi:+.1f}] | "
                   f"{p:.4f} | {ap_:.4f} | {'**supported**' if sup else 'not supported'}"
                   f"{'' if (ap_ <= ALPHA_FW) == sup else ' (Holm disagrees)'} |")
        summary.setdefault(sel, {})[hid] = dict(contrast=f"{arm} - {ref}", group=grp, weighting=wt, predicted=direc,
                                                estimate=est, ci=[lo, hi], p=p, holm_p=ap_, supported=sup, n=n)
    summary[sel]["physics_reference"] = P
    summary[sel]["validation"] = val
    out.append("")

os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
open(a.out, "w").write("\n".join(out) + "\n")
json.dump(summary, open(os.path.splitext(a.out)[0] + ".json", "w"), indent=1, default=float)
print("\n".join(out))
