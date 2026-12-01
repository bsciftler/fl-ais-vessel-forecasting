"""LaTeX tables for the manuscript, built only from the result files (no new statistics).

  tab_A1_equal.tex       equal-cumulative-update selection: errors and sparse-vs-CV intervals
  tab_A2_type.tex        mean paired difference vs Local by vessel type (fixed rounds)
  tab_A3_sensitivity.tex paired difference vs Local excluding sailing/pleasure craft
  tab_A4_tuning.tex      tuning grid: validation errors of every tuning run (seed 0)
  tab_4_replication.tex  pre-registered hypotheses H1-H4: original (code check) and replication

Usage: .venv/bin/python scripts/paper_tables.py --summary results/fl_summary.md \
    --extra-summary results/with_baselines/fl_summary.md --tune-log results/logs/tune3_log.txt \
    [--prereg results/replication/prereg_r1.json --prereg-original results/prereg_codecheck_original.json] \
    --out results/tables
"""
import argparse
import json
import os
import re

ap = argparse.ArgumentParser()
ap.add_argument("--summary", required=True)
ap.add_argument("--extra-summary")
ap.add_argument("--tune-log")
ap.add_argument("--prereg")
ap.add_argument("--prereg-original")
ap.add_argument("--out", default="results/tables")
a = ap.parse_args()
os.makedirs(a.out, exist_ok=True)

NAME = {"CV": "CV", "CTRV": "CTRV", "linear fit": "Linear fit", "local": "Local", "pooled": "Pooled",
        "fedavg 0.25": "FedAvg 25\\%", "fedavg 0.5": "FedAvg 50\\%", "fedavg 1": "FedAvg 100\\%",
        "fedavg 1 uniform": "FedAvg 100\\% uniform", "fedavg 0.25 +FT": "FedAvg 25\\% + FT",
        "fedavg 0.5 +FT": "FedAvg 50\\% + FT", "fedavg 1 +FT": "FedAvg 100\\% + FT",
        "fedavg 1 uniform +FT": "FedAvg 100\\% uniform + FT"}
ORDER = list(NAME)
KEY = ["CV", "pooled", "fedavg 0.25", "fedavg 1 uniform", "fedavg 0.25 +FT", "fedavg 1 uniform +FT"]


def parse_md(path):
    out, sec, tab, head = {}, "", "main", None
    for raw in open(path, encoding="utf-8"):
        line = raw.rstrip("\n")
        if line.startswith("## "):
            sec, tab, head = line[3:].strip(), "main", None
        elif line.startswith("### "):
            tab, head = line[4:].strip(), None
        elif not line.startswith("|"):
            head = None
        elif not line.startswith("|---"):
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            if head is None:
                head = cells
                out.setdefault((sec, tab), []).append([])
            else:
                out[(sec, tab)][-1].append(dict(zip(head, cells)))
    return out


def tbl(md, sec, prefix, i=0):
    for (s, t), ts in md.items():
        if s == sec and t.startswith(prefix):
            return ts[i] if len(ts) > i else []
    return []


def merged(sec, prefix, key="method"):
    rows = tbl(S, sec, prefix)
    if E:
        have = {(r[key], r.get("group")) for r in rows}
        rows = rows + [r for r in tbl(E, sec, prefix) if (r[key], r.get("group")) not in have]
    return rows


def tex_num(s):
    return str(s).replace("-", "$-$").replace("$-$$-$", "--")


def write(name, caption, label, colspec, header, body, note=""):
    size = "\\footnotesize" if name.startswith("tab_4") else "\\small"
    sep = "2.5pt" if name.startswith("tab_4") else "4pt"
    lines = ["\\begin{table}[!t]", f"\\processtable{{{caption}\\label{{{label}}}}}",
             f"{{{size}\\setlength{{\\tabcolsep}}{{{sep}}}\\begin{{tabular}}{{{colspec}}}", "\\toprule", header + " \\\\", "\\midrule"]
    lines += [r + " \\\\" for r in body]
    lines += ["\\bottomrule", "\\end{tabular}}{" + note + "}", "\\end{table}"]
    open(os.path.join(a.out, name), "w").write("\n".join(lines) + "\n")
    print("wrote", name)


S = parse_md(a.summary)
E = parse_md(a.extra_summary) if a.extra_summary and os.path.exists(a.extra_summary) else {}
FIX, EQ = "Fixed number of rounds", "Equal cumulative client updates"

# A1 equal-update selection
main = {r["method"]: r for r in merged(EQ, "main")}
cv = {r["method"]: r for r in merged(EQ, "Paired difference vs CV ") if r["group"] == "sparse"}
body = []
for k in ORDER:
    if k in main:
        r = main[k]
        ci = "---" if k == "CV" else f"{tex_num(cv[k]['mean diff [m]'])} [{tex_num(cv[k]['95 % CI'].strip('[]'))}]"
        mb = "" if r["MB exchanged"] in ("0", "") else f"{float(r['MB exchanged']) / 1000:.1f}"
        body.append(f"{NAME[k]} & {r['all']} & {r['sparse']} & {r['rich']} & {r['turning']} & {ci} & {mb}")
write("tab_A1_equal.tex", "Equal cumulative client updates: test error at +5 min [m] (vessel-equal, mean of five seeds), "
      "paired difference versus CV for sparse vessels, and data exchanged [GB].", "tab:A1", "lrrrrcr",
      "Arm & All & Sparse & Rich & Turning & Sparse vs CV [95\\% CI] & GB", body)

# A2 by vessel type (fixed)
rows = tbl(S, FIX, "Mean paired difference vs local by vessel type")
body = []
for r in rows:
    n = re.search(r"\((\d+)\)", r["CV"]).group(1)
    cells = [tex_num(r[k].split(" (")[0]) if k in r else "" for k in KEY]
    body.append(f"{r['type'][0].upper() + r['type'][1:]} & {n} & " + " & ".join(cells))
SHORT = {"CV": "CV", "pooled": "Pooled", "fedavg 0.25": "FA 25\\%", "fedavg 1 uniform": "FA unif.",
         "fedavg 0.25 +FT": "FA 25\\% +FT", "fedavg 1 uniform +FT": "FA unif. +FT"}
write("tab_A2_type.tex", "Mean paired difference in test error versus Local by vessel type [m] (fixed rounds; negative = "
      "better than Local). FA = FedAvg; unif. = uniform client weights at 100\\% participation. High-speed craft and "
      "dredge/dive/military have only four vessels each.", "tab:A2",
      "lr" + "r" * len(KEY), "Vessel type & $n$ & " + " & ".join(SHORT[k] for k in KEY), body)

# A3 sensitivity excluding sailing/pleasure (fixed)
rows = tbl(S, FIX, "Sensitivity: paired difference vs local")
title = next(t for (s, t) in S if s == FIX and t.startswith("Sensitivity"))
nves = re.search(r"\((\d+) vessels\)", title).group(1)
body = []
for k in KEY:
    rr = {r["group"]: r for r in rows if r["method"] == k}
    if rr:
        body.append(f"{NAME[k]} & " + " & ".join(
            f"{tex_num(rr[g]['mean diff [m]'])} [{tex_num(rr[g]['95 % CI'].strip('[]'))}]" for g in ("sparse", "rich", "all")))
sp = next((r["vessels"] for r in rows if r["group"] == "sparse"), "")
ri = next((r["vessels"] for r in rows if r["group"] == "rich"), "")
write("tab_A3_sensitivity.tex", f"Sensitivity analysis excluding sailing/pleasure craft ({nves} vessels: {sp} sparse, "
      f"{ri} rich): paired difference versus Local [m] with 95\\% vessel-bootstrap interval (fixed rounds).",
      "tab:A3", "lccc", "Arm & Sparse & Rich & All", body)

# A4 tuning grid
if a.tune_log and os.path.exists(a.tune_log):
    txt = open(a.tune_log).read()
    rows = re.findall(r"^\s*(fedavg|local|pooled)\s+([0-9.e-]+)\s+(\d+)\s+(\d+)\s+([0-9.]+)\s+([0-9.]+)\s+(\d+)\s+([0-9.]+)\s*$",
                      txt, re.M)
    body = []
    for arm, lr, K, R, val, cvv, best, mins in rows:
        armname = {"fedavg": "FedAvg 100\\%", "local": "Local", "pooled": "Pooled"}[arm]
        body.append(f"{armname} & {float(lr):g} & "
                    f"{K if arm == 'fedavg' else '---'} & {R} & {float(val):.1f} & {best if arm != 'local' else '---'}")
    write("tab_A4_tuning.tex", "Hyper-parameter tuning on the validation weeks (seed 0; CV validation error 502.0 m): "
          "every tuning run of stages 1, 1b and 1c, sorted by arm and validation error. The selected configurations "
          "(first row of each arm) were frozen for all final runs.", "tab:A4", "lrrrrr",
          "Arm & lr & $K$ & Rounds & Validation [m] & Best round", body,
          "Local: validation error at the best common round; per-vessel selection is applied in the final runs.")

# Table 4 replication
if a.prereg and os.path.exists(a.prereg):
    rep = json.load(open(a.prereg))["fixed"]
    org = json.load(open(a.prereg_original))["fixed"] if a.prereg_original and os.path.exists(a.prereg_original) else {}
    SHORTC = {"fedavg 0.25 - CV": "FedAvg 25\\% $-$ CV", "fedavg 1 uniform - CV": "Uniform $-$ CV",
              "fedavg 1 uniform - fedavg 1": "Uniform $-$ FedAvg 100\\%", "fedavg 0.25 +FT - local": "FedAvg 25\\% + FT $-$ Local"}
    ci = lambda r: tex_num(f"{r['estimate']:+.1f} [{r['ci'][0]:+.1f}, {r['ci'][1]:+.1f}]")
    body = []
    for h in ("H1", "H2", "H3", "H4"):
        r, o = rep[h], org.get(h)
        hp = f"{r['holm_p']:.3f}" if r["holm_p"] >= 0.001 else "$<$0.001"
        body.append(f"{h} & {SHORTC.get(r['contrast'], r['contrast'])} & {r['group']} & {ci(o) if o else '---'} & "
                    f"{ci(r)} & {hp} & {'yes' if r['supported'] else 'no'}")
    write("tab_4_replication.tex", "Pre-registered hypotheses: estimate [m] and 95\\% vessel-bootstrap interval in the "
          "original study and in the replication (7 Aug--1 Oct 2023), Holm-adjusted one-sided $p$ in the replication, and "
          "whether the hypothesis is supported (interval on the predicted side of 0). Predicted: $<$ 0 for H1, H2 and H4, "
          "$>$ 0 for H3. Uniform = FedAvg 100\\% with uniform client weights. H3 weights each forecast equally; the "
          "others weight each vessel equally. Physics reference chosen on validation: "
          f"{NAME.get(rep['physics_reference'], rep['physics_reference'])}. The original column comes from the registered "
          "analysis script run on the original runs; its bootstrap resamples differ from those of Table~\\ref{tab:main}, so "
          "interval limits differ by up to 0.6 m while the estimates are identical.", "tab:replication", "llllllc",
          "& Contrast & Vessels & Original & Replication & Holm $p$ & Supported", body)
