"""Compare a reproduced fl_summary.md with the original one, number by number.

It compares every error in the main tables (all / sparse / rich / straight / turning / low-speed) and every
paired mean difference, for both selection rules. GPU training is not bit-for-bit deterministic, so small
differences are expected; the 5-seed means typically move by about 1-3 m.
Usage: .venv/bin/python scripts/compare_results.py results/fl_summary.md results/repro/nyh_2023/fl_summary.md
"""
import argparse

ap = argparse.ArgumentParser()
ap.add_argument("reference")
ap.add_argument("reproduced")
ap.add_argument("--tol", type=float, default=5.0, help="metres")
ap.add_argument("--out")
a = ap.parse_args()
MAIN_COLS = ["all", "sparse", "rich", "straight", "turning", "low-speed"]


def num(s):
    try:
        v = float(s.split()[0])
    except (ValueError, IndexError):
        return None
    return None if v != v else v     # drop NaN


def parse(path):
    vals, sec, tab, head = {}, "", "main", []
    for line in open(path):
        line = line.rstrip("\n")
        if line.startswith("## "):
            sec, tab, head = line[3:].strip(), "main", []
        elif line.startswith("### "):
            tab, head = line[4:].strip(), []
        elif line.startswith("|") and not line.startswith("|---"):
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            if cells[0] in ("method", "type"):
                head = cells
                continue
            if len(head) > 1 and head[1] == "seeds":                 # main error table
                for col in MAIN_COLS:
                    v = num(cells[head.index(col)])
                    if v is not None:
                        vals[(sec, "error", cells[0], col)] = v
            elif len(head) > 2 and head[1] == "group" and head[2].startswith("mean diff"):
                v = num(cells[2])
                if v is not None:
                    vals[(sec, tab.split(";")[0], cells[0], cells[1])] = v
    return vals


ref, new = parse(a.reference), parse(a.reproduced)
keys = [k for k in ref if k in new]
missing = [k for k in ref if k not in new]
diffs = sorted(((abs(new[k] - ref[k]), k) for k in keys), reverse=True)
bad = [(d, k) for d, k in diffs if d > a.tol]
out = ["# Reproduction check", "",
       f"Reference: `{a.reference}`  |  reproduced: `{a.reproduced}`  |  tolerance {a.tol:g} m", "",
       f"- Numbers compared: {len(keys)} (missing in the reproduction: {len(missing)})",
       f"- Largest absolute difference: {diffs[0][0]:.1f} m" if diffs else "- nothing to compare",
       f"- Differences above {a.tol:g} m: {len(bad)}", "",
       "**VERDICT: REPRODUCED within tolerance**" if not bad and not missing and keys else
       "**VERDICT: CHECK the differences below**", "",
       "## 15 largest differences", "", "| section | table | method | column/group | original | reproduced | diff |",
       "|---|---|---|---|---|---|---|"]
for d, k in diffs[:15]:
    out.append(f"| {k[0]} | {k[1]} | {k[2]} | {k[3]} | {ref[k]:.1f} | {new[k]:.1f} | {new[k] - ref[k]:+.1f} |")
if missing:
    out += ["", "## Missing in the reproduction", ""] + [f"- {k}" for k in missing[:30]]
txt = "\n".join(out) + "\n"
print(txt)
if a.out:
    open(a.out, "w").write(txt)
