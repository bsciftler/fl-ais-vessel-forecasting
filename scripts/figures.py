"""Paper figures, built only from the result files (no retraining, no new statistics).

Figures 3-6 are drawn from the Markdown result tables, so every plotted number and interval is the
one reported in the text. Figure 1 needs the filtered AIS daily files. Figure 2 (set-up diagram) is
TikZ in the manuscript.

  fig_area      Figure 1  density of AIS fixes in the study box
  fig_motion    Figure 3  error by motion category (straight / turning / low-speed) per arm
  fig_forest    Figure 4  paired differences vs CV and vs Local, sparse and rich, 95 % CI
  fig_tradeoff  Figure 5  vessel-equal vs window-weighted error per arm, and window share by type
  fig_comm      Figure 6  data exchanged per vessel vs error, FedAvg 25/50/100 %, fixed and equal

Usage:
  .venv/bin/python scripts/figures.py --summary results/fl_summary.md --posthoc results/posthoc.md \
      [--extra-summary results/with_baselines/fl_summary.md] [--ais-dir data/ais_nyh_2023 \
      --first-day 2023-06-05 --last-day 2023-07-30 --box 40.35,41.00,-74.35,-73.55] --out results/figures
--extra-summary only adds arms that are missing from --summary (e.g. CTRV, linear fit); the arms of
--summary keep their own numbers, so figures and text always agree.
"""
import argparse
import glob
import json
import os
import re

import matplotlib
import matplotlib.ticker
import numpy as np
import pandas as pd

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.colors import LinearSegmentedColormap, LogNorm  # noqa: E402
from matplotlib.lines import Line2D  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("--summary", required=True)
ap.add_argument("--posthoc", required=True)
ap.add_argument("--extra-summary")
ap.add_argument("--rep-summary", help="fl_summary.md of the replication: draws fig_replication")
ap.add_argument("--runs", help="runs folder (per-vessel CSVs): window counts for Fig. 3 and the history figure")
ap.add_argument("--ais-dir")
ap.add_argument("--first-day")
ap.add_argument("--last-day")
ap.add_argument("--box", default="40.35,41.00,-74.35,-73.55", help="lat_min,lat_max,lon_min,lon_max")
ap.add_argument("--out", default="results/figures")
ap.add_argument("--formats", default="pdf,png", help="comma list, e.g. pdf,png,tif")
ap.add_argument("--section", default="Fixed number of rounds", help="main selection rule for Figs 3-5")
a = ap.parse_args()
os.makedirs(a.out, exist_ok=True)

# ---------------------------------------------------------------- style (print-safe, journal width)
W = 5.0                                    # in; Journal of Navigation text width 127 mm
INK, INK2, RULE = "#191919", "#666666", "#d9d9d9"
BLUE, ORANGE, AQUA, GREY = "#257de0", "#f47230", "#00b894", "#8c8c8c"   # validated slots 1-3 + neutral
plt.rcParams.update({
    "font.family": "serif", "font.serif": ["STIXGeneral", "Times New Roman", "DejaVu Serif"],
    "mathtext.fontset": "stix", "font.size": 8, "axes.labelsize": 8, "xtick.labelsize": 7,
    "ytick.labelsize": 7, "legend.fontsize": 7, "axes.edgecolor": INK2, "axes.labelcolor": INK,
    "xtick.color": INK2, "ytick.color": INK2, "text.color": INK, "axes.spines.top": False,
    "axes.spines.right": False, "axes.linewidth": 0.6, "xtick.major.width": 0.6,
    "ytick.major.width": 0.6, "legend.frameon": False, "savefig.dpi": 600, "pdf.fonttype": 42,
    "ps.fonttype": 42})

# label in the result files -> (display name, colour, marker, filled)
ARMS = {
    "CV": ("CV", GREY, "D", True),
    "CTRV": ("CTRV", GREY, "v", True),
    "linear fit": ("Linear fit", GREY, "^", True),
    "local": ("Local", ORANGE, "s", True),
    "pooled": ("Pooled", AQUA, "P", True),
    "fedavg 0.25": ("FedAvg 25%", BLUE, "o", True),
    "fedavg 0.5": ("FedAvg 50%", BLUE, "o", True),
    "fedavg 1": ("FedAvg 100%", BLUE, "o", True),
    "fedavg 1 uniform": ("FedAvg 100% uniform", BLUE, "s", True),
    "fedavg 0.25 +FT": ("FedAvg 25% + FT", BLUE, "o", False),
    "fedavg 0.5 +FT": ("FedAvg 50% + FT", BLUE, "o", False),
    "fedavg 1 +FT": ("FedAvg 100% + FT", BLUE, "o", False),
    "fedavg 1 uniform +FT": ("FedAvg 100% uniform + FT", BLUE, "s", False),
}
ORDER = list(ARMS)


def save(fig, name):
    for fmt in a.formats.split(","):
        fig.savefig(os.path.join(a.out, f"{name}.{fmt}"), bbox_inches="tight",
                    **({"pil_kwargs": {"compression": "tiff_lzw"}, "dpi": 600} if fmt == "tif" else {}))  # print: 600 dpi
    plt.close(fig)
    print("wrote", name)


def grid(ax, axis="x"):
    ax.grid(axis=axis, color=RULE, linewidth=0.5)
    ax.set_axisbelow(True)


def dot(ax, x, y, arm, size=4.5, **kw):
    _, c, m, filled = ARMS[arm]
    ax.plot(x, y, m, ms=size, color=c, mfc=c if filled else "white", mew=1.0, zorder=3, **kw)


# ---------------------------------------------------------------- parse the Markdown result tables
def parse_md(path):
    """{(section, subsection): [table, ...]}, each table a list of {header: cell} rows."""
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


def num(s):
    try:
        v = float(str(s).replace("%", "").split()[0])
    except (ValueError, IndexError):
        return np.nan
    return v


def ci(s):
    m = re.match(r"\[\s*([-+0-9.]+),\s*([-+0-9.]+)\]", str(s))
    return (float(m.group(1)), float(m.group(2))) if m else (np.nan, np.nan)


def tables(md, section, prefix):
    for (sec, tab), tbls in md.items():
        if sec == section and tab.startswith(prefix):
            return tbls
    return []


def main_table(md, section):
    t = tables(md, section, "main")
    return pd.DataFrame(t[0]).set_index("method") if t else pd.DataFrame()


def paired(md, section, ref):
    rows = []
    for t in tables(md, section, f"Paired difference vs {ref} "):
        for r in t:
            lo, hi = ci(r["95 % CI"])
            rows.append(dict(method=r["method"], group=r["group"], diff=num(r["mean diff [m]"]), lo=lo, hi=hi))
    return pd.DataFrame(rows)


summ = parse_md(a.summary)
extra = parse_md(a.extra_summary) if a.extra_summary and os.path.exists(a.extra_summary) else {}
post = parse_md(a.posthoc)


def merged_main(section):
    m = main_table(summ, section)
    if extra:
        e = main_table(extra, section)
        m = pd.concat([m, e.loc[[i for i in e.index if i not in m.index]]])
    return m


def merged_paired(section, ref):
    p = paired(summ, section, ref)
    if extra:
        e = paired(extra, section, ref)
        p = pd.concat([p, e[~e.method.isin(p.method)]], ignore_index=True)
    return p


SEC = a.section
MAIN = merged_main(SEC)
arms = [x for x in ORDER if x in MAIN.index]
n_vessels = int(re.search(r"Vessels: (\d+)", open(a.summary, encoding="utf-8").read()).group(1))

# ---------------------------------------------------------------- Figure 3: motion categories
MOTION = [x for x in ["CV", "local", "pooled", "fedavg 0.25", "fedavg 1", "fedavg 1 uniform", "fedavg 0.25 +FT",
                      "fedavg 1 uniform +FT"] if x in MAIN.index]
counts = {}
if a.runs and os.path.exists(os.path.join(a.runs, "cv", "per_vessel_fixed.csv")):
    c = pd.read_csv(os.path.join(a.runs, "cv", "per_vessel_fixed.csv"))
    counts = {"straight": int(c.n_straight.sum()), "turning": int(c.n_turning.sum()), "low-speed": int(c.n_slow.sum())}
tot = sum(counts.values()) or 1
cats = [("straight", "Straight"), ("turning", "Turning"), ("low-speed", "Low-speed (SOG ≤ 3 kn)")]
fig, axs = plt.subplots(1, 3, figsize=(W, 0.25 * len(MOTION) + 0.9), sharey=True)
y = np.arange(len(MOTION))[::-1]
for ax, (col, title) in zip(axs, cats):
    vals = MAIN.loc[MOTION, col].map(num).values
    cv = num(MAIN.loc["CV", col])
    ax.axvline(cv, color=GREY, lw=0.8, ls="--", zorder=1)
    span = np.nanmax(vals) - np.nanmin(vals) + 1
    for yi, arm, v in zip(y, MOTION, vals):
        ax.plot([cv, v], [yi, yi], color=RULE, lw=1.2, zorder=2)
        dot(ax, v, yi, arm)
        ax.annotate(f"{v:.0f}", (v, yi), xytext=(0, 5.5), textcoords="offset points", ha="center",
                    fontsize=6, color=INK2, zorder=4,           # white backing keeps the CV line off the digits
                    bbox=dict(boxstyle="square,pad=0.08", fc="white", ec="none"))
    sub = f"\n{counts[col]:,} windows ({100 * counts[col] / tot:.0f}%)" if col in counts else ""
    ax.set_title(title + sub, fontsize=7.5, loc="left")
    ax.set_xlabel("Error at +5 min [m]")
    grid(ax)
    ax.set_xlim(np.nanmin(vals) - 0.12 * span, np.nanmax(vals) + 0.12 * span)
    ax.set_ylim(-0.6, len(MOTION) - 0.3)
axs[0].set_yticks(y, [ARMS[x][0] for x in MOTION])
axs[0].tick_params(axis="y", length=0)
fig.tight_layout(w_pad=0.8)
save(fig, "fig_motion")

# ---------------------------------------------------------------- Figure 4: forest plot
farms = [x for x in arms if x not in ("CTRV", "linear fit")]   # D-31: reported in Table 3, not plotted
fig, axs = plt.subplots(1, 2, figsize=(W, 0.26 * len(farms) + 0.9), sharey=True)
y = np.arange(len(farms))[::-1]
G = [("sparse", "Sparse vessels (192)", BLUE, "o", True, 0.14), ("rich", "Rich vessels (777)", ORANGE, "s", False, -0.14)]
for ax, ref, title in ((axs[0], "CV", "vs CV"), (axs[1], "local", "vs Local")):
    p = merged_paired(SEC, ref)
    ax.axvline(0, color=INK2, lw=0.8, zorder=1)
    for yi, arm in zip(y, farms):
        if arm == ref:
            ax.text(0, yi, " reference", va="center", ha="left", fontsize=6.5, color=INK2)
            continue
        for g, _, c, m, filled, off in G:
            r = p[(p.method == arm) & (p.group == g)]
            if r.empty:
                continue
            r = r.iloc[0]
            ax.plot([r.lo, r.hi], [yi + off] * 2, color=c, lw=1.2, solid_capstyle="round", zorder=2)
            ax.plot(r["diff"], yi + off, m, ms=4.2, color=c, mfc=c if filled else "white", mew=1.0, zorder=3)
    ax.set_title(f"Paired difference {title}", fontsize=8, loc="left")
    ax.set_xlabel("Difference in error [m]")
    grid(ax)
axs[0].set_yticks(y, [ARMS[x][0] for x in farms])
axs[0].tick_params(axis="y", length=0)
handles = [Line2D([], [], marker=m, color=c, mfc=c if f else "white", mew=1.0, lw=1.2, ms=4.2, label=lab)
           for _, lab, c, m, f, _ in G]
fig.legend(handles=handles, loc="lower center", ncol=3, bbox_to_anchor=(0.55, -0.02),
           title="negative = better than the reference", title_fontsize=7)
fig.tight_layout(rect=(0, 0.07, 1, 1), w_pad=1.6)
save(fig, "fig_forest")

# ---------------------------------------------------------------- Figure 5: weighting trade-off
p1 = tables(post, SEC, "P1.")
if p1:
    t = pd.DataFrame(p1[0]).set_index("method")
    tarms = [x for x in ORDER if x in t.index]
    shares = pd.DataFrame(p1[1])
    fig, (ax, bx) = plt.subplots(1, 2, figsize=(W, 0.24 * len(tarms) + 0.9),
                                 gridspec_kw={"width_ratios": [1.35, 1]})
    y = np.arange(len(tarms))[::-1]
    ve, ww = t.loc[tarms, "vessel-equal all"].map(num).values, t.loc[tarms, "window-weighted all"].map(num).values
    for yi, v1, v2 in zip(y, ve, ww):
        ax.plot([v1, v2], [yi, yi], color=RULE, lw=1.4, zorder=1)
    ax.plot(ve, y, "o", ms=4.5, color=BLUE, zorder=3, label="Every vessel counts equally")
    ax.plot(ww, y, "s", ms=4.5, color=ORANGE, mfc="white", mew=1.0, zorder=3, label="Every forecast counts equally")
    ax.set_yticks(y, [ARMS[x][0] for x in tarms])
    ax.tick_params(axis="y", length=0)
    ax.set_xlabel("Test error at +5 min, all vessels [m]")
    ax.set_title("(a) Error under two weightings", fontsize=8, loc="left")
    grid(ax)
    shares["vessels"] = shares["vessels"].map(num)
    shares["windows"] = shares["test windows"].map(num)
    shares = shares.sort_values("windows")
    big = shares[shares.windows / shares.windows.sum() >= 0.01]
    rest = shares[shares.windows / shares.windows.sum() < 0.01]
    if len(rest):
        big = pd.concat([pd.DataFrame([{"type": "other types (<1%)", "vessels": rest.vessels.sum(),
                                        "windows": rest.windows.sum()}]), big], ignore_index=True)
    yy = np.arange(len(big))
    vs = 100 * big.vessels / shares.vessels.sum()
    ws = 100 * big.windows / shares.windows.sum()
    bx.barh(yy + 0.19, vs, height=0.36, color=BLUE, label="Share of vessels")
    bx.barh(yy - 0.19, ws, height=0.36, color="white", edgecolor=ORANGE, hatch="//////", lw=0.8,
            label="Share of test forecasts")
    bx.set_yticks(yy, [s[0].upper() + s[1:] for s in big["type"]])
    bx.tick_params(axis="y", length=0)
    bx.set_xlabel("Share [%]")
    bx.set_title("(b) Who produces the forecasts", fontsize=8, loc="left")
    grid(bx)
    h1, l1 = ax.get_legend_handles_labels()
    h2, l2 = bx.get_legend_handles_labels()
    fig.legend(h1 + h2, l1 + l2, loc="lower center", ncol=2, bbox_to_anchor=(0.5, -0.03))
    fig.tight_layout(rect=(0, 0.1, 1, 1), w_pad=1.2)
    save(fig, "fig_tradeoff")
else:
    print("skip fig_tradeoff: P1 tables not found in", a.posthoc)

# ---------------------------------------------------------------- Figure 6: communication vs accuracy
secs = [("Fixed number of rounds", True, "fixed rounds"), ("Equal cumulative client updates", False, "equal client updates")]
fig, axs = plt.subplots(1, 2, figsize=(W, 2.3), sharex=True)
for ax, col, title in ((axs[0], "all", "(a) All vessels"), (axs[1], "sparse", "(b) Sparse vessels")):
    ref = merged_main(secs[0][0])
    for arm, ls in (("CV", "--"), ("local", ":"), ("pooled", "-.")):
        if arm in ref.index:
            v = num(ref.loc[arm, col])
            ax.axhline(v, color=ARMS[arm][1], lw=0.9, ls=ls, zorder=1)
            ax.annotate(ARMS[arm][0], (1.0, v), xycoords=("axes fraction", "data"), xytext=(2, 0),
                        textcoords="offset points", va="center", fontsize=6.5, color=INK2)
    for sec, filled, _ in secs:
        m = merged_main(sec)
        for fam, c, mk in (("", BLUE, "o"), (" +FT", ORANGE, "^")):
            xs, ys, labs = [], [], []
            for frac, lab in (("0.25", "25%"), ("0.5", "50%"), ("1", "100%")):
                k = f"fedavg {frac}{fam}"
                if k in m.index:
                    xs.append(num(m.loc[k, "MB exchanged"]) / n_vessels)
                    ys.append(num(m.loc[k, col]))
                    labs.append(lab)
            if not xs:
                continue
            ax.plot(xs, ys, color=c, lw=0.9, ls="-" if filled else (0, (2, 1.5)), zorder=2)
            ax.plot(xs, ys, mk, ms=4.5, color=c, mfc=c if filled else "white", mew=1.0, zorder=3)
            if filled and not fam:
                for x_, y_, l_ in zip(xs, ys, labs):
                    ax.annotate(l_, (x_, y_), xytext=(0, 5), textcoords="offset points", ha="center",
                                fontsize=6.5, color=INK2)
    ax.set_xscale("log")
    ax.xaxis.set_major_locator(matplotlib.ticker.FixedLocator([10, 20, 50, 100]))
    ax.xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f"{v:g}"))
    ax.xaxis.set_minor_formatter(matplotlib.ticker.NullFormatter())
    ax.set_xlim(12, 130)
    ax.set_xlabel("Data exchanged per vessel [MB]")
    ax.set_title(title, fontsize=8, loc="left")
    grid(ax, "both")
axs[0].set_ylabel("Test error at +5 min [m]")
handles = [Line2D([], [], color=BLUE, marker="o", ms=4.5, lw=0.9, label="FedAvg"),
           Line2D([], [], color=ORANGE, marker="^", ms=4.5, lw=0.9, label="FedAvg + FT"),
           Line2D([], [], color=INK2, marker="o", ms=4.5, lw=0.9, label="fixed rounds"),
           Line2D([], [], color=INK2, marker="o", mfc="white", ms=4.5, lw=0.9, ls=(0, (2, 1.5)),
                  label="equal client updates")]
fig.legend(handles=handles, loc="lower center", ncol=4, bbox_to_anchor=(0.5, -0.04))
fig.tight_layout(rect=(0, 0.07, 0.96, 1), w_pad=2.0)
save(fig, "fig_comm")

# ---------------------------------------------------------------- Figure: original vs replication (D-33)
if a.rep_summary and os.path.exists(a.rep_summary):
    R = parse_md(a.rep_summary)
    RARMS = ["local", "pooled", "fedavg 0.25", "fedavg 1", "fedavg 1 uniform", "fedavg 0.25 +FT", "fedavg 1 uniform +FT"]
    fig, axs = plt.subplots(1, 2, figsize=(W, 0.3 * len(RARMS) + 1.0), sharey=True)
    y = np.arange(len(RARMS))[::-1]
    STUD = [("Original (5 Jun-30 Jul)", summ, BLUE, "o", True, 0.13), ("Replication (7 Aug-1 Oct)", R, ORANGE, "s", False, -0.13)]
    for ax, ref, grp, title in ((axs[0], "CV", "sparse", "(a) Sparse vessels vs CV"), (axs[1], "local", "all", "(b) All vessels vs Local")):
        ax.axvline(0, color=INK2, lw=0.8, zorder=1)
        for lab, md, c, mk, filled, off in STUD:
            p = paired(md, SEC, ref)
            for yi, arm in zip(y, RARMS):
                if arm == ref:
                    continue
                r = p[(p.method == arm) & (p.group == grp)]
                if r.empty:
                    continue
                r = r.iloc[0]
                ax.plot([r.lo, r.hi], [yi + off] * 2, color=c, lw=1.2, solid_capstyle="round", zorder=2)
                ax.plot(r["diff"], yi + off, mk, ms=4.2, color=c, mfc=c if filled else "white", mew=1.0, zorder=3)
        for yi, arm in zip(y, RARMS):
            if arm == ref:
                ax.text(0, yi, " reference", va="center", ha="left", fontsize=6.5, color=INK2)
        ax.set_title(title, fontsize=8, loc="left")
        ax.set_xlabel("Difference in error [m]")
        grid(ax)
    axs[0].set_yticks(y, [ARMS[x][0] for x in RARMS])
    axs[0].tick_params(axis="y", length=0)
    handles = [Line2D([], [], marker=mk, color=c, mfc=c if f else "white", mew=1.0, lw=1.2, ms=4.2, label=lab)
               for lab, _, c, mk, f, _ in STUD]
    fig.legend(handles=handles, loc="lower center", ncol=2, bbox_to_anchor=(0.55, -0.02),
               title="negative = better than the reference; 95 % vessel-bootstrap intervals", title_fontsize=7)
    fig.tight_layout(rect=(0, 0.09, 1, 1), w_pad=1.6)
    save(fig, "fig_replication")

# ---------------------------------------------------------------- Figure 7: benefit by local history (post-hoc, D-31)
if a.runs and os.path.isdir(a.runs):
    rows = []
    for mp in sorted(glob.glob(os.path.join(a.runs, "*", "meta.json"))):
        m = json.load(open(mp))
        if not m.get("done") or m.get("tag"):
            continue
        for suffix, label in (("", m["label"]), ("_ft", m["label"] + " +FT")):
            f = os.path.join(os.path.dirname(mp), "per_vessel_fixed" + suffix + ".csv")
            if os.path.exists(f):
                d = pd.read_csv(f, usecols=["client", "train", "fde"])
                d["cfg"] = label
                rows.append(d)
    pv = pd.concat(rows, ignore_index=True)
    Wv = pv.groupby(["client", "cfg"]).fde.mean().unstack("cfg")
    tr = pv.groupby("client").train.first()
    BINS = [(1, 1, "1"), (2, 3, "2–3"), (4, 10, "4–10"), (11, 30, "11–30"), (31, 100, "31–100"), (101, 10 ** 9, ">100")]
    HARMS = [x for x in ["local", "pooled", "fedavg 0.25", "fedavg 1 uniform", "fedavg 0.25 +FT"] if x in Wv]
    rng = np.random.default_rng(0)
    hist_rows = []
    fig, ax = plt.subplots(figsize=(W, 2.6))
    ax.axhline(0, color=GREY, lw=0.9, ls="--", zorder=1)
    ax.annotate("CV", (1.0, 0), xycoords=("axes fraction", "data"), xytext=(3, 0), textcoords="offset points",
                va="center", fontsize=6.5, color=INK2)
    offs = np.linspace(-0.26, 0.26, len(HARMS))
    for off, arm in zip(offs, HARMS):
        xs_, ms_, los, his = [], [], [], []
        for i, (b0, b1, _) in enumerate(BINS):
            sel = tr[(tr >= b0) & (tr <= b1)].index
            d = (Wv.loc[sel, arm] - Wv.loc[sel, "CV"]).dropna().values
            if len(d) < 2:
                continue
            bs = d[rng.integers(0, len(d), (2000, len(d)))].mean(1)
            xs_.append(i + off); ms_.append(d.mean()); los.append(np.percentile(bs, 2.5)); his.append(np.percentile(bs, 97.5))
            hist_rows.append(dict(arm=arm, bin=BINS[i][2], vessels=len(d), mean_vs_cv=round(d.mean(), 1),
                                  ci_lo=round(los[-1], 1), ci_hi=round(his[-1], 1), share_better=round(float((d < 0).mean()), 3)))
        _, c, mk, filled = ARMS[arm]
        ax.vlines(xs_, los, his, color=c, lw=1.1, zorder=2)
        ax.plot(xs_, ms_, mk, ms=4.3, color=c, mfc=c if filled else "white", mew=1.0, zorder=3, label=ARMS[arm][0])
    nb = [int(((tr >= b0) & (tr <= b1)).sum()) for b0, b1, _ in BINS]
    ax.set_xticks(range(len(BINS)), [f"{lab}\n({n})" for (_, _, lab), n in zip(BINS, nb)])
    ax.axvspan(-0.5, 1.5, color=RULE, alpha=0.35, zorder=0, lw=0)
    ax.text(0.5, 0.98, "sparse (1–3)", transform=ax.get_xaxis_transform(), ha="center", va="top", fontsize=6.5, color=INK2)
    ax.set_xlim(-0.5, len(BINS) - 0.5)
    ax.set_xlabel("Training passages of the vessel (number of vessels)")
    ax.set_ylabel("Error relative to CV [m]")
    grid(ax, "y")
    fig.legend(loc="lower center", ncol=len(HARMS), bbox_to_anchor=(0.5, -0.02), handletextpad=0.3, columnspacing=1.0)
    fig.tight_layout(rect=(0, 0.08, 0.97, 1))
    save(fig, "fig_history")
    pd.DataFrame(hist_rows).to_csv(os.path.join(a.out, "fig_history_values.csv"), index=False)
else:
    print("skip fig_history: pass --runs")

# ---------------------------------------------------------------- Figure 1: study area (needs AIS files)
if a.ais_dir and os.path.isdir(a.ais_dir):
    la0, la1, lo0, lo1 = map(float, a.box.split(","))
    files = sorted(glob.glob(os.path.join(a.ais_dir, "AIS_NYH_*.csv.gz")))
    day = lambda f: os.path.basename(f)[8:18].replace("_", "-")
    files = [f for f in files if (not a.first_day or day(f) >= a.first_day) and (not a.last_day or day(f) <= a.last_day)]
    nx, ny = 480, 390
    H = np.zeros((ny, nx))
    for f in files:
        d = pd.read_csv(f, usecols=["LAT", "LON"])
        h, _, _ = np.histogram2d(d.LAT, d.LON, bins=[ny, nx], range=[[la0, la1], [lo0, lo1]])
        H += h
    blues = LinearSegmentedColormap.from_list("blues", ["#cce3fd", "#6aabf1", "#257de0", "#1757ac", "#0e3d7e"])
    blues.set_bad("white")
    fig, ax = plt.subplots(figsize=(0.85 * W, 0.85 * W))
    im = ax.imshow(np.ma.masked_less(H, 1), origin="lower", extent=[lo0, lo1, la0, la1], cmap=blues,
                   norm=LogNorm(vmin=1, vmax=max(H.max(), 10)), interpolation="nearest",
                   aspect=1 / np.cos(np.deg2rad((la0 + la1) / 2)))
    ax.set_xlabel("Longitude [°]")
    ax.set_ylabel("Latitude [°]")
    for s in ax.spines.values():
        s.set_visible(True)
        s.set_color(INK2)
    cb = fig.colorbar(im, ax=ax, fraction=0.035, pad=0.02)
    cb.set_label("AIS fixes per cell (log scale)")
    cb.outline.set_visible(False)
    ax.text(0.015, 0.985, f"{len(files)} days, {int(H.sum()):,} fixes; cell ≈ {(lo1 - lo0) / nx * 111e3 * np.cos(np.deg2rad(la0)):.0f} m",
            transform=ax.transAxes, fontsize=6.5, color=INK2, va="top")
    save(fig, "fig_area")
else:
    print("skip fig_area: pass --ais-dir with the filtered AIS daily files")
