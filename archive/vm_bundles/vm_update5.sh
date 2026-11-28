cd ~/paper3
cat > scripts/tune3.sh <<'TUNE3'
#!/usr/bin/env bash
# Stage 1c - final tuning extension (validation only, seed 0). Selection after this stage is frozen.
# FedAvg: lr 3e-2 x K 20 (lr edge) and lr 1e-2 x K 10 (bracket K at the chosen lr), 1000 rounds.
# Pooled: lr {1e-3, 3e-3} at 3000 rounds (still improving at 1000; far fewer samples seen than FedAvg).
# Usage: scripts/tune3.sh work/w8 [runs_tune]
set -uo pipefail
DATA=${1:?data folder}; OUT=${2:-runs_tune}
cd "$(dirname "$0")/.."
J="$OUT/jobs3.txt"
C="--data $DATA --out $OUT --seed 0"
cat > "$J" <<EOF
$C --arm fedavg --frac 1.0 --lr 0.03 --local-steps 20 --rounds 1000 --ft-rounds 0 --tag lr0.03_K20_R1000
$C --arm pooled --lr 0.003 --rounds 3000 --tag lr0.003_R3000
$C --arm pooled --lr 0.001 --rounds 3000 --tag lr0.001_R3000
$C --arm fedavg --frac 1.0 --lr 0.01 --local-steps 10 --rounds 1000 --ft-rounds 0 --tag lr0.01_K10_R1000
EOF
scripts/gpu_queue.sh "$J" "$OUT/logs"
.venv/bin/python scripts/select_hparams.py "$OUT" --write "$DATA/tuned.json"
TUNE3
chmod +x scripts/tune3.sh
echo "=== update 5 installed ==="
