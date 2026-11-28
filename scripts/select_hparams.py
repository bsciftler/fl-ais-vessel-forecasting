"""Pick hyper-parameters from the tuning runs by validation error (vessel-equal mean).

pooled / fedavg: validation error of the selected global checkpoint.
local:           validation error at the best common round (not the per-vessel selection,
                 which is optimistic and would favour noisier settings).
The round budget is part of the configuration and is written to tuned.json per arm.
Warnings: chosen value at the edge of its grid; best round in the last 10 % of the budget.
Usage: .venv/bin/python scripts/select_hparams.py runs_tune --write work/w8/tuned.json
"""
import argparse
import glob
import json
import os

import pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("runs")
ap.add_argument("--write", required=True)
a = ap.parse_args()

rows = []
for f in glob.glob(os.path.join(a.runs, "*", "meta.json")):
    m = json.load(open(f))
    if not m.get("done"):
        continue
    local = m["arm"] == "local"
    rows.append(dict(arm=m["arm"], lr=m["lr"], K=m["local_steps"], rounds=m["rounds"],
                     val=m["val_global_round"] if local else m["val_selected"], cv_val=m["cv_val"],
                     best_round=m["global_round"] if local else m["round_equal"],
                     minutes=round(m["seconds"] / 60, 1)))
df = pd.DataFrame(rows).sort_values(["arm", "val"])
pd.set_option("display.width", 200)
print(df.to_string(index=False, float_format=lambda v: f"{v:.4g}"))

tuned = {}
for arm, g in df.groupby("arm"):
    b = g.iloc[0]
    tuned[arm] = {"lr": float(b.lr), "rounds": int(b.rounds)}
    if arm == "fedavg":
        tuned[arm]["local_steps"] = int(b.K)
    notes = []
    for col in (["lr", "K"] if arm == "fedavg" else ["lr"]):
        vals = sorted(g[col].unique())
        if len(vals) > 1 and b[col] in (vals[0], vals[-1]):
            notes.append(f"{col} at grid edge")
    if arm != "local" and b.best_round >= 0.9 * b.rounds:
        notes.append(f"best round {int(b.best_round)}/{int(b.rounds)}: still improving")
    print(f"{arm:7s} -> {tuned[arm]}  val {b.val:.1f} m (CV {b.cv_val:.1f} m)"
          + (f"   NOTE: {'; '.join(notes)}" if notes else ""))
json.dump(tuned, open(a.write, "w"), indent=1)
print("wrote", a.write)
