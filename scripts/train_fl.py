"""Run one experiment arm. Test-set errors are computed ONCE, on the validation-selected
checkpoints, after training has finished.

  .venv/bin/python scripts/train_fl.py --data work/w8 --arm fedavg --frac 0.25 --seed 1 \
      --tuned work/w8/tuned.json --out runs

arms: cv | local | pooled | fedavg   (fedavg also writes personalised "+FT" results)
Outputs in <out>/<name>/: meta.json, curve*.csv, per_vessel_{fixed,equal}[_ft].csv
A finished run (meta.json with "done": true) is skipped unless --force.
"""
import argparse
import json
import os
import sys
import time

import numpy as np
import pandas as pd
import torch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fl_core as fc  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("--data", required=True)
ap.add_argument("--arm", required=True, choices=["cv", "ctrv", "linfit", "local", "pooled", "fedavg"])
ap.add_argument("--frac", type=float, default=1.0, help="fedavg participation fraction")
ap.add_argument("--uniform", action="store_true", help="fedavg: equal client weights")
ap.add_argument("--seed", type=int, default=1)
ap.add_argument("--out", default="runs")
ap.add_argument("--tag", default="", help="suffix for the run name (used by tuning)")
ap.add_argument("--tuned", help="JSON with tuned hyper-parameters per arm (overrides defaults)")
ap.add_argument("--force", action="store_true")
# model / optimisation (pre-specified defaults; lr and fedavg local steps are tuned)
ap.add_argument("--hidden", type=int, default=64)
ap.add_argument("--rounds", type=int, default=400)
ap.add_argument("--local-steps", type=int, default=10)
ap.add_argument("--batch", type=int, default=64)
ap.add_argument("--pooled-batch", type=int, default=1024)
ap.add_argument("--pooled-steps", type=int, default=50,
                help="pooled optimiser steps per round (400 x 50 x 1024 = ~8 passes over training data)")
ap.add_argument("--lr", type=float, default=1e-3)
ap.add_argument("--eval-every", type=int, default=10)
ap.add_argument("--loss", choices=["fde", "mse"], default="fde")
ap.add_argument("--clip", type=float, default=5.0, help="per-client gradient-norm clip (0 = off)")
ap.add_argument("--ft-rounds", type=int, default=30, help="fedavg fine-tuning rounds (x10 steps; 0 = off)")
ap.add_argument("--ft-lr", type=float, default=None, help="default: tuned local lr")
ap.add_argument("--no-rotate", action="store_true")
ap.add_argument("--no-residual", action="store_true")
args = ap.parse_args()

if args.tuned:
    tuned = json.load(open(args.tuned))
    for k, v in tuned.get(args.arm, {}).items():
        setattr(args, k, v)
    if args.ft_lr is None:
        args.ft_lr = tuned.get("local", {}).get("lr")
if args.ft_lr is None:
    args.ft_lr = args.lr

PHYS_LABEL = {"cv": "CV", "ctrv": "CTRV", "linfit": "linear fit"}   # training-free baselines (D-25)
if args.arm in PHYS_LABEL:
    name, label = args.arm, PHYS_LABEL[args.arm]
elif args.arm == "fedavg":
    name = f"fedavg_f{args.frac:g}{'_uni' if args.uniform else ''}_s{args.seed}"
    label = f"fedavg {args.frac:g}" + (" uniform" if args.uniform else "")
else:
    name, label = f"{args.arm}_s{args.seed}", args.arm
if args.tag:
    name += f"_{args.tag}"
odir = os.path.join(args.out, name)
mpath = os.path.join(odir, "meta.json")
if not args.force and os.path.exists(mpath) and json.load(open(mpath)).get("done"):
    print(f"skip {name} (already done)")
    sys.exit(0)
os.makedirs(odir, exist_ok=True)

dev = torch.device("cuda" if torch.cuda.is_available() else "cpu")
torch.manual_seed(args.seed)
np.random.seed(args.seed)
gen = torch.Generator(device=dev).manual_seed(args.seed)
cpu_gen = torch.Generator().manual_seed(args.seed)
t0 = time.time()

D = fc.Data.load(args.data, dev, rotate=not args.no_rotate, residual=not args.no_residual,
                 baselines=(args.arm,) if args.arm in ("ctrv", "linfit") else ())
meta = dict(vars(args), name=name, label=label, n_clients=D.N, n_val_vessels=int(D.has_val.sum()),
            n_params=fc.n_params(len(fc.FEATURES), args.hidden),
            windows=[D.rng[s][1] - D.rng[s][0] for s in range(3)],
            torch=torch.__version__, device=torch.cuda.get_device_name() if dev.type == "cuda" else "cpu",
            cv_val=fc.val_score(D, fc.val_errors(D, None)))
print(f"[{name}] {D.N} vessels ({meta['n_val_vessels']} with validation windows), "
      f"CV validation error {meta['cv_val']:.1f} m", flush=True)


def write(df, fname):
    df.to_csv(os.path.join(odir, fname))


if args.arm in PHYS_LABEL:
    tab = fc.test_table(D, None, base=args.arm)
    meta["baseline_val"] = fc.val_score(D, fc.val_errors(D, None, base=args.arm))
    for sel in ("fixed", "equal"):
        write(tab, f"per_vessel_{sel}.csv")
        meta[f"val_{sel}"], meta[f"bytes_{sel}"] = meta["baseline_val"], 0

elif args.arm == "local":
    init = fc.init_params(1, args.hidden, gen, dev, zero_head=D.residual)
    sel_p, curve, info = fc.train_personal(D, init, args.rounds, args.lr, args.local_steps,
                                           args.eval_every, args, gen, name)
    pd.DataFrame(curve).to_csv(os.path.join(odir, "curve.csv"), index=False)
    tab = fc.test_table(D, sel_p)
    for sel in ("fixed", "equal"):
        write(tab, f"per_vessel_{sel}.csv")
        meta[f"val_{sel}"], meta[f"bytes_{sel}"] = info["val_selected"], 0
    meta.update(info)

else:  # pooled / fedavg
    best, curve = fc.train_global(D, args, gen, cpu_gen, name)
    pd.DataFrame(curve).to_csv(os.path.join(odir, "curve.csv"), index=False)
    ft_cache = {}
    for sel in ("fixed", "equal"):
        b = best[sel]
        write(fc.test_table(D, b["params"]), f"per_vessel_{sel}.csv")
        meta.update({f"val_{sel}": b["val"], f"round_{sel}": b["round"],
                     f"bytes_{sel}": b["bytes"], f"updates_{sel}": b["updates"]})
        if args.arm == "fedavg" and args.ft_rounds > 0:
            if b["round"] not in ft_cache:   # fixed == equal when frac = 1: fine-tune once
                ft_p, ft_curve, ft_info = fc.train_personal(D, b["params"], args.ft_rounds, args.ft_lr,
                                                            10, 1, args, gen, f"{name} +FT({sel})")
                ft_cache[b["round"]] = (fc.test_table(D, ft_p), ft_curve, ft_info)
            tab, ft_curve, ft_info = ft_cache[b["round"]]
            write(tab, f"per_vessel_{sel}_ft.csv")
            pd.DataFrame(ft_curve).to_csv(os.path.join(odir, f"curve_ft_{sel}.csv"), index=False)
            meta[f"ft_{sel}"] = ft_info
    meta["val_selected"] = best["equal"]["val"]

meta["seconds"] = time.time() - t0
meta["done"] = True
json.dump(meta, open(mpath, "w"), indent=1, default=float)
print(f"[{name}] done in {meta['seconds']:.0f}s -> {odir}", flush=True)
