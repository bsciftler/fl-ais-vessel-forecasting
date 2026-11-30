#!/usr/bin/env bash
# One-command reproduction: download -> cohort audit -> preprocessing -> checks -> (tuning) -> final runs
# -> analysis -> post-hoc analysis -> comparison with the original results -> provenance record.
#
#   ./reproduce.sh                                   # the published study (config/nyh_2023.env)
#   ./reproduce.sh config/my_study.env               # an edited copy of the config
#   STAGES="analyze posthoc compare" ./reproduce.sh  # only some stages
#   NGPU=2 ./reproduce.sh                            # use only the first 2 GPUs
#   RUNS=runs_final STAGES="setup analyze compare" ./reproduce.sh   # re-analyse the original runs
# Any variable of the config file can be overridden from the environment like this.
#
# Every stage can be resumed: finished downloads, windows and runs are skipped, so after an
# interruption you just run the same command again. Logs go to logs/<STUDY>/<stage>.log.
# Runs on Linux. A GPU is strongly recommended: about 2 h on 4x NVIDIA L4 with frozen tuning.
set -euo pipefail
cd "$(dirname "$0")"
CONFIG=${1:-config/nyh_2023.env}
[[ -f "$CONFIG" ]] || { echo "config not found: $CONFIG" >&2; exit 1; }
# environment variables override the config file, e.g.  RUNS=runs_final ./reproduce.sh
saved=""
for k in $(grep -oE '^[A-Z_][A-Z0-9_]*=' "$CONFIG" | tr -d '='); do
  [[ -n "${!k+x}" ]] && saved+="$k=$(printf %q "${!k}")"$'\n'
done
set -a; source "$CONFIG"; eval "$saved"; set +a
ALL="setup download audit preprocess verify test tune train analyze posthoc prereg figures compare provenance"
STAGES=${STAGES:-$ALL}
PY=.venv/bin/python
LOG=logs/$STUDY
mkdir -p "$LOG" "$RESULTS"
say() { echo; echo "=== $(date -u +%H:%M:%S) [$STUDY] $* ==="; }
has() { [[ " $STAGES " == *" $1 "* ]]; }
run() { local n=$1; shift; "$@" 2>&1 | tee "$LOG/$n.log"; }
cp "$CONFIG" "$RESULTS/config_used.env"
[[ -z $saved ]] || printf '\n# environment overrides of this run\n%s' "$saved" >> "$RESULTS/config_used.env"

if has setup; then
  say "setup: system tools and Python environment"
  need=()
  command -v bsdtar >/dev/null || need+=(libarchive-tools)
  command -v curl   >/dev/null || need+=(curl)
  python3 -c "import ensurepip" 2>/dev/null || need+=(python3-venv)
  if ((${#need[@]})); then
    if command -v apt-get >/dev/null; then sudo apt-get update -qq && sudo apt-get install -y -qq "${need[@]}"
    else echo "please install: ${need[*]} (bsdtar, curl, Python 3 venv)" >&2; exit 1; fi
  fi
  [[ -x $PY ]] || python3 -m venv .venv
  REQ=requirements-lock.txt                  # exact versions of the original run (Linux, CUDA 13)
  [[ ${LOCKED:-1} == 1 ]] || REQ=requirements.txt
  run setup .venv/bin/pip install -q -r "$REQ"
  $PY -c "import sys, torch; print('python', sys.version.split()[0], '| torch', torch.__version__,
          '| CUDA', torch.cuda.is_available(), '| GPUs', torch.cuda.device_count())" | tee -a "$LOG/setup.log"
fi

if has download; then
  say "download: NOAA AIS $FIRST_DAY..$LAST_DAY, lat $LAT_MIN..$LAT_MAX, lon $LON_MIN..$LON_MAX -> $AIS_DIR"
  run download scripts/download_ais_nyh.sh "$FIRST_DAY" "$LAST_DAY" "$DL_JOBS"
fi

DAYS=(--first-day "$FIRST_DAY" --last-day "$LAST_DAY" --train-end "$TRAIN_END" --val-end "$VAL_END")
if has audit; then
  say "audit: passages, splits, eligible vessels -> $RESULTS/audit"
  run audit $PY scripts/cohort_audit.py "$AIS_DIR" "${DAYS[@]}" --out "$RESULTS/audit"
fi

if has preprocess; then
  if [[ -s $WORK/windows.npz && -s $WORK/vessels.csv ]]; then say "preprocess: $WORK exists, skipped"
  else
    say "preprocess: 10-min history -> +5-min windows -> $WORK"
    run preprocess $PY scripts/preprocess.py "$AIS_DIR" "${DAYS[@]}" --out "$WORK"
  fi
fi

if has verify; then
  say "verify: data hashes against the original run"
  for pair in "windows.npz:${REF_WINDOWS_SHA256:-}" "vessels.csv:${REF_VESSELS_SHA256:-}"; do
    f=${pair%%:*}; ref=${pair#*:}
    h=$(sha256sum "$WORK/$f" | cut -d' ' -f1)
    if [[ -z $ref ]]; then echo "$f  $h  (no reference: new study)"
    elif [[ $h == "$ref" ]]; then echo "$f  identical to the original run"
    else echo "WARNING $f differs from the original run ($h)."
         echo "        Usual causes: NOAA re-issued a daily file, or other package versions (LOCKED=0)."
         echo "        Continuing; check the audit numbers against results/audit_8wk or the paper."; fi
  done | tee "$LOG/verify.log"
fi

if has test; then
  say "test: correctness checks (synthetic + real data)"
  run test $PY scripts/test_fl.py --data "$WORK"
fi

if has tune; then
  if [[ $TUNING == full ]]; then
    say "tune: stages 1, 1b, 1c on the validation split (seed 0) -> $WORK/tuned.json"
    run tune scripts/tune_all.sh "$WORK" "$TUNE_RUNS"
  else
    say "tune: frozen hyper-parameters from $TUNED_JSON"
    cp "$TUNED_JSON" "$WORK/tuned.json"; cat "$WORK/tuned.json"; echo
  fi
fi

if has train; then
  say "train: CV, local, pooled, FedAvg 25/50/100 % (+FT), FedAvg uniform; seeds 1..$SEEDS -> $RUNS"
  run train scripts/run_all.sh "$WORK" "$RUNS" "$SEEDS"
  if grep -q "FAIL" "$LOG/train.log"; then echo "some runs failed: see $LOG/train.log and $RUNS/logs" >&2; exit 1; fi
fi

if has analyze; then
  say "analyze: pre-specified analysis -> $RESULTS/fl_summary.md"
  run analyze $PY scripts/analyze.py "$RUNS" --out "$RESULTS/fl_summary.md" > /dev/null
fi

if has posthoc; then
  say "posthoc: post-hoc analyses P1-P4 -> $RESULTS/posthoc.md"
  run posthoc $PY scripts/posthoc.py "$RUNS" --data "$WORK" --out "$RESULTS/posthoc.md" > /dev/null
fi

if has prereg && [[ ${PREREG:-0} == 1 ]]; then
  say "prereg: pre-registered hypotheses H1-H4 (PREREGISTRATION_R1.md) -> $RESULTS/prereg_r1.md"
  run prereg $PY scripts/prereg_r1.py "$RUNS" --out "$RESULTS/prereg_r1.md"
fi

if has figures; then
  say "figures: paper figures from the result tables (+ AIS density map) -> $RESULTS/figures"
  run figures $PY scripts/figures.py --summary "$RESULTS/fl_summary.md" --posthoc "$RESULTS/posthoc.md" \
      --ais-dir "$AIS_DIR" --first-day "$FIRST_DAY" --last-day "$LAST_DAY" \
      --box "$LAT_MIN,$LAT_MAX,$LON_MIN,$LON_MAX" --out "$RESULTS/figures"
fi

if has compare && [[ -n ${REF_SUMMARY:-} && -f $REF_SUMMARY && -f $RESULTS/fl_summary.md ]]; then
  say "compare: $RESULTS/fl_summary.md vs $REF_SUMMARY (tolerance $TOL_M m)"
  run compare $PY scripts/compare_results.py "$REF_SUMMARY" "$RESULTS/fl_summary.md" --tol "$TOL_M" \
      --out "$RESULTS/comparison.md"
fi

if has provenance; then
  say "provenance -> $RESULTS/provenance"
  P=$RESULTS/provenance; mkdir -p "$P"
  sha256sum "$WORK"/windows.npz "$WORK"/vessels.csv "$WORK"/tuned.json "$CONFIG" \
            scripts/*.py scripts/*.sh reproduce.sh > "$P/sha256.txt" 2>/dev/null || true
  .venv/bin/pip freeze > "$P/pip_freeze.txt"
  { $PY -c "import sys; print('python', sys.version)"; nvidia-smi -L 2>/dev/null || echo "no GPU";
    uname -a; date -u; git rev-parse HEAD 2>/dev/null && git status --short | head -20 || echo "not a git checkout"
  } > "$P/env.txt"
  ls "$AIS_DIR"/AIS_NYH_*.csv.gz | wc -l > "$P/n_daily_files.txt"
fi

say "done: results in $RESULTS"
