cd ~/paper3
cat > scripts/posthoc.py <<'POSTHOC'
"""POST-HOC analyses - declared 28 Nov 2026, AFTER the final test results were seen (see DECISION_LOG.md, D-17).
Descriptive only: 95 % CIs are unadjusted vessel-bootstrap intervals and are not confirmatory.

P1  window-weighted error (every test forecast counts equally - the traffic-operator view) next to the
    pre-specified vessel-equal metric; paired differences vs Local and CV; test-window share by vessel type.
P2  sparse / rich vessels split into sailing/pleasure vs all other types; paired differences vs CV and Local.
P3  vessels with vs without validation windows (Local falls back to the best common round without them).
P4  direct paired contrasts for statements made in the discussion of the main results (only these are tested).

Usage: .venv/bin/python scripts/posthoc.py runs_final --data work/w8 --out results/posthoc.md
"""
import argparse
import glob
import json
import os

import numpy as np
import pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("runs")
ap.add_argument("--data", required=True, help="folder with vessels.csv (for validation-window counts)")
ap.add_argument("--out", default="results/posthoc.md")
ap.add_argument("--boot", type=int, default=10000)
a = ap.parse_args()
rng = np.random.default_rng(0)
PLEASURE = "sailing/pleasure"
ORDER = ["CV", "local", "pooled", "fedavg 0.25", "fedavg 0.5", "fedavg 1", "fedavg 1 uniform",
         "fedavg 0.25 +FT", "fedavg 0.5 +FT", "fedavg 1 +FT", "fedavg 1 uniform +FT"]
CONTRASTS = [  # (method, reference) - statements made in the discussion of the main results
    ("fedavg 1 uniform", "fedavg 1"),          # equal vs sample-count weighting
    ("fedavg 1 uniform", "pooled"),            # equal-weight FedAvg vs centralised pooling
    ("fedavg 1 uniform +FT", "fedavg 1 +FT"),  # weighting effect after fine-tuning
    ("fedavg 0.25 +FT", "pooled"),             # personalised FL vs centralised pooling
    ("fedavg 1 uniform +FT", "pooled"),
    ("fedavg 0.25 +FT", "fedavg 0.25"),        # value of fine-tuning
    ("fedavg 0.25", "fedavg 1"),               # participation rate
]


def load(sel):
    rows = []
    for mp in sorted(glob.glob(os.path.join(a.runs, "*", "meta.json"))):
        m = json.load(open(mp))
        if not m.get("done") or m.get("tag"):
            continue
        d = os.path.dirname(mp)
        for suffix, label in (("", m["label"]), ("_ft", m["label"] + " +FT")):
            f = os.path.join(d, f"per_vessel_{sel}{suffix}.csv")
            if os.path.exists(f):
                df = pd.read_csv(f)
                df["cfg"], df["seed"] = label, (m["seed"] if m["arm"] != "cv" else 0)
                rows.append(df)
    df = pd.concat(rows, ignore_index=True)
    seeds = df.groupby("cfg").seed.nunique()
    W = df.groupby(["client", "cfg"]).fde.mean().unstack("cfg")   # per-vessel error, averaged over seeds
    info = df.drop_duplicates("client").set_index("client")[["group", "type_group", "train", "n_test"]]
    return W.join(info), seeds


def stat(d, w=None):
    """Weighted mean difference, 95 % vessel-bootstrap CI, n vessels, share (of weight) improved."""
    d = np.asarray(d, float)
    w = np.ones_like(d) if w is None else np.asarray(w, float)
    ok = ~np.isnan(d)
    d, w = d[ok], w[ok]
    n = len(d)
    if n < 2:
        return np.nan, np.nan, np.nan, n, np.nan
    bs = []
    for s in range(0, a.boot, 1000):
        idx = rng.integers(0, n, (min(1000, a.boot - s), n))
        bs.append((w[idx] * d[idx]).sum(1) / w[idx].sum(1))
    lo, hi = np.percentile(np.concatenate(bs), [2.5, 97.5])
    return (w * d).sum() / w.sum(), lo, hi, n, (w * (d < 0)).sum() / w.sum()


def table(W, pairs, strata, weighted=False, share_label="share of vessels improved"):
    out = [f"| method | reference | group | mean diff [m] | 95 % CI | vessels | {share_label} |",
           "|---|---|---|---|---|---|---|"]
    for c, ref in pairs:
        if c not in W or ref not in W:
            continue
        for g, mask in strata:
            m = mask.values
            mu, lo, hi, n, sh = stat((W[c] - W[ref]).values[m], W.n_test.values[m] if weighted else None)
            out.append(f"| {c} | {ref} | {g} | {mu:+.1f} | [{lo:+.1f}, {hi:+.1f}] | {n} | {sh:.0%} |")
    return out


ves = pd.read_csv(os.path.join(a.data, "vessels.csv"), index_col="client")
out = ["# Post-hoc analyses (declared after the test results were seen; descriptive, not confirmatory)", "",
       "Declared 28 Nov 2026 after `results/fl_summary.md` was read (DECISION_LOG.md, D-17). "
       "CIs: 95 %, vessel bootstrap, 10 000 resamples, no multiplicity adjustment. "
       "Negative differences = method better than reference. Per-vessel errors are averaged over seeds first.", ""]

for sel, title in (("fixed", "Fixed number of rounds"), ("equal", "Equal cumulative client updates")):
    W, seeds = load(sel)
    W = W.join(ves[["win_val"]])
    cfgs = [c for c in ORDER if c in W] + sorted(set(seeds.index) - set(ORDER))
    sp, pl, hv = W.group == "sparse", W.type_group == PLEASURE, W.win_val > 0
    allv = sp | ~sp
    G3 = [("sparse", sp), ("rich", ~sp), ("all", allv)]
    vs = lambda ref: [(c, ref) for c in cfgs if c != ref]

    out += [f"## {title}", "", "Seeds per configuration: " +
            ", ".join(f"{c} {int(seeds.get(c, 0))}" for c in cfgs), ""]

    # P1 ------------------------------------------------------------------------------------------
    out += ["### P1. Window-weighted error (each test forecast counts equally)", "",
            "| method | vessel-equal all | window-weighted all | window-weighted sparse | window-weighted rich |",
            "|---|---|---|---|---|"]
    for c in cfgs:
        ww = lambda m: (W[c][m] * W.n_test[m]).sum() / W.n_test[m].sum()
        out.append(f"| {c} | {W[c].mean():.1f} | {ww(allv):.1f} | {ww(sp):.1f} | {ww(~sp):.1f} |")
    tw = W.groupby("type_group").agg(vessels=("n_test", "size"), windows=("n_test", "sum"))
    tw["share"] = tw.windows / tw.windows.sum()
    out += ["", "Test-window share by vessel type (what the window-weighted metric is dominated by):", "",
            "| type | vessels | test windows | share of windows |", "|---|---|---|---|"]
    out += [f"| {t} | {int(r.vessels)} | {int(r.windows)} | {r.share:.1%} |"
            for t, r in tw.sort_values("windows", ascending=False).iterrows()]
    for ref in ("local", "CV"):
        out += ["", f"Window-weighted paired difference vs {ref}:", ""]
        out += table(W, vs(ref), G3, weighted=True, share_label="share of windows on improved vessels")

    # P2 ------------------------------------------------------------------------------------------
    G4 = [("sparse, sailing/pleasure", sp & pl), ("sparse, other types", sp & ~pl),
          ("rich, sailing/pleasure", ~sp & pl), ("rich, other types", ~sp & ~pl)]
    for ref in ("CV", "local"):
        out += ["", f"### P2. Paired difference vs {ref} by group x sailing/pleasure (vessel-equal)", ""]
        out += table(W, vs(ref), G4)

    # P3 ------------------------------------------------------------------------------------------
    G5 = [("sparse, with val windows", sp & hv), ("sparse, no val windows", sp & ~hv),
          ("rich, with val windows", ~sp & hv), ("rich, no val windows", ~sp & ~hv)]
    out += ["", "### P3. Vessels with vs without validation windows", "",
            "| group | vessels | with val windows | without |", "|---|---|---|---|"]
    for g, m in (("sparse", sp), ("rich", ~sp), ("all", allv)):
        out.append(f"| {g} | {int(m.sum())} | {int((m & hv).sum())} | {int((m & ~hv).sum())} |")
    for ref in ("CV", "local"):
        out += ["", f"Paired difference vs {ref} (vessel-equal):", ""]
        out += table(W, [(c, ref) for c in ("local", "pooled", "fedavg 0.25", "fedavg 1", "fedavg 1 uniform",
                                              "fedavg 0.25 +FT", "fedavg 1 uniform +FT") if c != ref], G5)

    # P4 ------------------------------------------------------------------------------------------
    out += ["", "### P4. Direct contrasts for statements in the discussion (vessel-equal)", ""]
    out += table(W, CONTRASTS, G3)
    out += ["", "Same contrasts, window-weighted:", ""]
    out += table(W, CONTRASTS, G3, weighted=True, share_label="share of windows on improved vessels")
    out.append("")

os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
open(a.out, "w").write("\n".join(out) + "\n")
print("\n".join(out[:60]))
print(f"... full output in {a.out}")
POSTHOC
# provenance record (D-17): data/code hashes, package versions, hardware
mkdir -p results/provenance
sha256sum work/w8/windows.npz work/w8/vessels.csv work/w8/tuned.json scripts/*.py scripts/*.sh > results/provenance/sha256.txt
.venv/bin/pip freeze > results/provenance/pip_freeze.txt
{ nvidia-smi -L; .venv/bin/python -c "import torch; print('torch', torch.__version__)"; uname -a; date -u; } > results/provenance/env.txt
ls data/ais_nyh_2023 | wc -l > results/provenance/n_daily_files.txt
echo "=== provenance written to results/provenance ==="
echo "=== update 6 installed ==="
