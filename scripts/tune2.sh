#!/usr/bin/env bash
# Stage 1b - extend the tuning grid where stage 1 hit its edges (validation only, seed 0).
# FedAvg: lr {3e-3, 1e-2} x K {20, 40} at 1000 rounds; pooled: lr {3e-3, 1e-2} at 1000 rounds;
# local: lr 1e-4 (local early-stops by round ~30, so 400 rounds stay).
# Results go into the same folder as stage 1; selection is over all runs together.
# Usage: scripts/tune2.sh work/w8 [runs_tune]
set -uo pipefail
DATA=${1:?data folder}; OUT=${2:-runs_tune}
cd "$(dirname "$0")/.."
J="$OUT/jobs2.txt"
C="--data $DATA --out $OUT --seed 0"
cat > "$J" <<EOF
$C --arm fedavg --frac 1.0 --lr 0.003 --local-steps 40 --rounds 1000 --ft-rounds 0 --tag lr0.003_K40_R1000
$C --arm fedavg --frac 1.0 --lr 0.01  --local-steps 40 --rounds 1000 --ft-rounds 0 --tag lr0.01_K40_R1000
$C --arm fedavg --frac 1.0 --lr 0.003 --local-steps 20 --rounds 1000 --ft-rounds 0 --tag lr0.003_K20_R1000
$C --arm fedavg --frac 1.0 --lr 0.01  --local-steps 20 --rounds 1000 --ft-rounds 0 --tag lr0.01_K20_R1000
$C --arm pooled --lr 0.003 --rounds 1000 --tag lr0.003_R1000
$C --arm pooled --lr 0.01  --rounds 1000 --tag lr0.01_R1000
$C --arm local  --lr 0.0001 --tag lr0.0001
EOF
scripts/gpu_queue.sh "$J" "$OUT/logs"
.venv/bin/python scripts/select_hparams.py "$OUT" --write "$DATA/tuned.json"
