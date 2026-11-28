#!/usr/bin/env bash
# Stage 2 - final runs with frozen hyper-parameters, seeds 1..S.
# Arms: CV; local; pooled; FedAvg at 25/50/100 % participation (+FT personalised results);
#       FedAvg 100 % with equal client weights (ablation).
# Usage: scripts/run_all.sh work/w8 runs [seeds=5]      (needs work/w8/tuned.json from tune.sh)
set -uo pipefail
DATA=${1:?data folder}; RUNS=${2:?runs folder}; SEEDS=${3:-5}
cd "$(dirname "$0")/.."
TUNED="$DATA/tuned.json"
[[ -f "$TUNED" ]] || { echo "missing $TUNED - run scripts/tune.sh first" >&2; exit 1; }
mkdir -p "$RUNS"; cp "$TUNED" "$RUNS/tuned_used.json"
J="$RUNS/jobs.txt"
C="--data $DATA --out $RUNS --tuned $TUNED"
echo "$C --arm cv" > "$J"
echo "$C --arm ctrv" >> "$J"      # training-free baselines added after the results (D-25)
echo "$C --arm linfit" >> "$J"
for s in $(seq 1 "$SEEDS"); do      # slowest jobs first for better GPU packing
  echo "$C --arm fedavg --frac 0.25 --seed $s" >> "$J"
  echo "$C --arm fedavg --frac 0.5 --seed $s"  >> "$J"
  echo "$C --arm local --seed $s"              >> "$J"
done
for s in $(seq 1 "$SEEDS"); do
  echo "$C --arm fedavg --frac 1.0 --seed $s"           >> "$J"
  echo "$C --arm fedavg --frac 1.0 --uniform --seed $s" >> "$J"
  echo "$C --arm pooled --seed $s"                      >> "$J"
done
scripts/gpu_queue.sh "$J" "$RUNS/logs"
