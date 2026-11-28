#!/usr/bin/env bash
# Paste this whole file into the VM terminal. Creates ~/paper3 with scripts, installs tools.
set -e
mkdir -p ~/paper3/scripts && cd ~/paper3
cat > scripts/download_ais_nyh.sh <<'EOF_DOWNLOAD_SH'
#!/usr/bin/env bash
# Download NOAA MarineCadastre daily AIS (US-wide, 1-min filtered) and keep only
# rows inside a New York Harbor approach bounding box. Raw files are streamed,
# never stored. Output: data/ais_nyh_2023/AIS_NYH_YYYY_MM_DD.csv.gz
#
# Usage: scripts/download_ais_nyh.sh 2023-06-05 2023-06-18 [parallel_jobs]
set -euo pipefail
command -v bsdtar >/dev/null || { echo "bsdtar missing (Linux: sudo apt-get install -y libarchive-tools)" >&2; exit 1; }

START=${1:?start date YYYY-MM-DD}
END=${2:?end date YYYY-MM-DD}
JOBS=${3:-3}

# Bounding box (WGS84). Covers Ambrose/Sandy Hook approaches, Lower & Upper Bay,
# Kill Van Kull, Newark Bay entrance, lower Hudson & East River.
LAT_MIN=40.35; LAT_MAX=41.00; LON_MIN=-74.35; LON_MAX=-73.55

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/data/ais_nyh_2023"
mkdir -p "$OUT"
BASE="https://coast.noaa.gov/htdata/CMSP/AISDataHandler"

one_day() {
  local d=$1 y m dd f url out tmp
  y=${d:0:4}; m=${d:5:2}; dd=${d:8:2}
  f="AIS_${y}_${m}_${dd}"
  url="$BASE/$y/$f.zip"
  out="$OUT/${f/AIS_/AIS_NYH_}.csv.gz"
  [[ -s "$out" ]] && { echo "skip $d (exists)"; return 0; }
  tmp="$out.part"
  # bsdtar can read a zip from a pipe; awk keeps header + rows in bbox.
  # Columns: MMSI,BaseDateTime,LAT,LON,SOG,COG,Heading,VesselName,IMO,CallSign,
  #          VesselType,Status,Length,Width,Draft,Cargo,TransceiverClass
  if curl -fsSL --retry 5 --retry-delay 10 "$url" \
     | bsdtar -xOf - \
     | awk -F, -v a="$LAT_MIN" -v b="$LAT_MAX" -v c="$LON_MIN" -v e="$LON_MAX" \
         'NR==1 || ($3+0>=a && $3+0<=b && $4+0>=c && $4+0<=e)' \
     | gzip -6 > "$tmp"; then
    mv "$tmp" "$out"
    echo "done $d  rows=$(( $(gzip -dc "$out" | wc -l) - 1 ))"
  else
    rm -f "$tmp"; echo "FAILED $d" >&2; return 1
  fi
}
export -f one_day; export OUT BASE LAT_MIN LAT_MAX LON_MIN LON_MAX

d="$START"; days=()
while [[ "$d" < "$END" || "$d" == "$END" ]]; do
  days+=("$d")
  # BSD date (macOS) first, GNU date (Linux / Google Cloud) as fallback
  d=$(date -j -v+1d -f %Y-%m-%d "$d" +%Y-%m-%d 2>/dev/null || date -d "$d + 1 day" +%Y-%m-%d)
done
printf '%s\n' "${days[@]}" | xargs -P "$JOBS" -I{} bash -c 'one_day {}'
echo "All requested days processed. Output in $OUT"
EOF_DOWNLOAD_SH
cat > scripts/cohort_audit.py <<'EOF_AUDIT_PY'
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


def passages(df):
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
    run_dur = df.groupby(run_id)["t"].transform(lambda s: (s.iloc[-1] - s.iloc[0]).total_seconds())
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
    return p.reset_index()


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
EOF_AUDIT_PY
cat > requirements.txt <<'EOF_REQ'
pandas
numpy
pyarrow
tabulate
EOF_REQ
chmod +x scripts/download_ais_nyh.sh
if command -v apt-get >/dev/null; then
  sudo apt-get update -qq && sudo apt-get install -y -qq libarchive-tools python3-venv python3-pip tmux curl
elif command -v dnf >/dev/null; then
  sudo dnf install -y bsdtar python3 python3-pip tmux curl
fi
python3 -m venv .venv && .venv/bin/pip install -q -r requirements.txt
echo; echo "=== setup OK: $(nproc) CPUs, $(df -h ~ | awk 'NR==2{print $4}') free ==="
