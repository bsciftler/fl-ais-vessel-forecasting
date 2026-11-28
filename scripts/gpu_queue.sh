#!/usr/bin/env bash
# Dynamic job queue over all visible GPUs: each GPU takes the next job as soon as it is free.
# Usage: scripts/gpu_queue.sh jobs.txt logdir      (one line of train_fl.py arguments per job)
# Finished runs are skipped by train_fl.py itself, so the queue can simply be re-run after a crash.
set -uo pipefail
JOBS=${1:?jobs file}; LOGS=${2:?log dir}
cd "$(dirname "$0")/.."
mapfile -t L < <(grep -v '^\s*$' "$JOBS")
PY=${PY:-.venv/bin/python}
# NGPU: use the first NGPU GPUs (default: all visible). No GPU -> one job at a time on the CPU (slow).
if [[ -z "${NGPU:-}" ]]; then NGPU=$( (nvidia-smi -L 2>/dev/null || true) | grep -c "^GPU" || true); fi
CPU=0; (( NGPU > 0 )) || { CPU=1; NGPU=1; echo "no GPU found: running jobs one at a time on the CPU (very slow)"; }
mkdir -p "$LOGS"
CNT=$(mktemp); echo 0 > "$CNT"
echo "$(date +%T)  ${#L[@]} jobs on $NGPU GPUs"

next_job() {
  ( flock 9; n=$(cat "$CNT"); echo $((n + 1)) > "$CNT"; echo "$n" ) 9>"$CNT.lock"
}

worker() {
  local g=$1 i j log
  while true; do
    i=$(next_job)
    (( i < ${#L[@]} )) || break
    j=${L[$i]}
    log="$LOGS/$(echo "$j" | sed 's/--data [^ ]*//; s/--out [^ ]*//; s/--tuned [^ ]*//' | tr -cd 'A-Za-z0-9._-' | cut -c1-150).log"
    local dev=$g; (( CPU )) && dev=""
    if CUDA_VISIBLE_DEVICES=$dev "$PY" scripts/train_fl.py $j > "$log" 2>&1; then
      echo "$(date +%T)  ok    [gpu$g] $j"
    else
      echo "$(date +%T)  FAIL  [gpu$g] $j   (log: $log)"
    fi
  done
}

for g in $(seq 0 $((NGPU - 1))); do worker "$g" & done
wait
rm -f "$CNT" "$CNT.lock"
echo "$(date +%T)  all jobs finished"
