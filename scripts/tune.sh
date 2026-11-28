#!/usr/bin/env bash
# Stage 1 - hyper-parameter selection on the VALIDATION split only (seed 0, never used later).
# Grid: lr in {3e-4, 1e-3, 3e-3} for pooled and local; lr x local steps K in {5, 10, 20} for
# FedAvg at full participation. The chosen values are frozen for every final run.
# Usage: scripts/tune.sh work/w8 [runs_tune]
set -uo pipefail
DATA=${1:?data folder}; OUT=${2:-runs_tune}
cd "$(dirname "$0")/.."
mkdir -p "$OUT"
J="$OUT/jobs.txt"; : > "$J"
for lr in 0.0003 0.001 0.003; do
  echo "--data $DATA --out $OUT --seed 0 --arm pooled --lr $lr --tag lr$lr" >> "$J"
  echo "--data $DATA --out $OUT --seed 0 --arm local  --lr $lr --tag lr$lr" >> "$J"
  for K in 5 10 20; do
    echo "--data $DATA --out $OUT --seed 0 --arm fedavg --frac 1.0 --lr $lr --local-steps $K --ft-rounds 0 --tag lr${lr}_K$K" >> "$J"
  done
done
scripts/gpu_queue.sh "$J" "$OUT/logs"
.venv/bin/python scripts/select_hparams.py "$OUT" --write "$DATA/tuned.json"
