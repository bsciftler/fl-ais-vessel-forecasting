#!/usr/bin/env bash
# Full hyper-parameter tuning exactly as in the paper: stage 1 (tune.sh), amendment 1 (tune2.sh) and
# amendment 2 (tune3.sh). All of it runs on the validation split with seed 0. The selection is made over
# all tuning runs together (select_hparams.py) and written to <data>/tuned.json.
# About 2 h on 4x NVIDIA L4.  Usage: scripts/tune_all.sh work/nyh_2023 runs_tune/nyh_2023
set -euo pipefail
DATA=${1:?data folder}; OUT=${2:?tuning runs folder}
cd "$(dirname "$0")/.."
scripts/tune.sh  "$DATA" "$OUT"
scripts/tune2.sh "$DATA" "$OUT"
scripts/tune3.sh "$DATA" "$OUT"
