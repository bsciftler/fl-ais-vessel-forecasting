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
ORDER = ["CV", "CTRV", "linear fit", "local", "pooled", "fedavg 0.25", "fedavg 0.5", "fedavg 1", "fedavg 1 uniform",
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
            df["cfg"], df["seed"] = label, (m["seed"] if m["arm"] not in ("cv", "ctrv", "linfit") else 0)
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
