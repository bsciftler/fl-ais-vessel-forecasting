#!/usr/bin/env bash
# Download NOAA MarineCadastre daily AIS (US-wide, 1-min filtered) and keep only
# rows inside a New York Harbor approach bounding box. Raw files are streamed,
# never stored. Output: $AIS_DIR/AIS_NYH_YYYY_MM_DD.csv.gz (default data/ais_nyh_2023)
#
# Usage: scripts/download_ais_nyh.sh 2023-06-05 2023-06-18 [parallel_jobs]
# Optional environment: AIS_DIR (output folder), LAT_MIN LAT_MAX LON_MIN LON_MAX (box).
set -euo pipefail
command -v bsdtar >/dev/null || { echo "bsdtar missing (Linux: sudo apt-get install -y libarchive-tools)" >&2; exit 1; }

START=${1:?start date YYYY-MM-DD}
END=${2:?end date YYYY-MM-DD}
JOBS=${3:-3}

# Bounding box (WGS84). Covers Ambrose/Sandy Hook approaches, Lower & Upper Bay,
# Kill Van Kull, Newark Bay entrance, lower Hudson & East River.
# Defaults = the published study; reproduce.sh passes the values from the config file.
LAT_MIN=${LAT_MIN:-40.35}; LAT_MAX=${LAT_MAX:-41.00}; LON_MIN=${LON_MIN:--74.35}; LON_MAX=${LON_MAX:--73.55}

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
AIS_DIR=${AIS_DIR:-data/ais_nyh_2023}
[[ $AIS_DIR == /* ]] && OUT=$AIS_DIR || OUT="$ROOT/$AIS_DIR"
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
