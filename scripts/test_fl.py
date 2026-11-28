"""Correctness checks for fl_core. Run before any experiment:

  .venv/bin/python scripts/test_fl.py                 # synthetic checks (seconds)
  .venv/bin/python scripts/test_fl.py --data work/w8  # + checks and timing on the real windows
"""
import argparse
import math
import os
import sys
import time

import numpy as np
import pandas as pd
import torch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fl_core as fc  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("--data")
a = ap.parse_args()
torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False
dev = torch.device("cuda" if torch.cuda.is_available() else "cpu")
results = []


def check(name, ok, detail=""):
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'}  {name}  {detail}", flush=True)


def synth(nc=4, per=(30, 8, 12), seed=0):
    """Small sorted dataset; client 3 has no validation windows."""
    rng = np.random.default_rng(seed)
    rows = []
    for s, n in enumerate(per):
        for c in range(nc):
            k = 0 if (s == 1 and c == 3) else n
            rows += [(s, c)] * k
    split, client = map(np.array, zip(*rows))
    N = len(split)
    X = rng.normal(size=(N, 10, 5)).astype(np.float32) * 50
    X[:, :, 2] = rng.uniform(0, 20, size=(N, 10))
    ang = rng.uniform(0, 2 * np.pi, size=(N, 10))
    X[:, :, 3], X[:, :, 4] = np.sin(ang), np.cos(ang)
    Y = (rng.normal(size=(N, 2)) * 300).astype(np.float32)
    CV = (Y + rng.normal(size=(N, 2)) * 80).astype(np.float32)
    turn = rng.random(N) < 0.3
    ves = pd.DataFrame(dict(MMSI=np.arange(nc) + 366000000, group=["sparse", "rich", "rich", "sparse"][:nc],
                            type_group="cargo", train=[1, 10, 10, 2][:nc]),
                       index=pd.Index(range(nc), name="client"))
    return dict(X=X, Y=Y, CV=CV, client=client, split=split, turn=turn), ves


class Cfg:
    batch, pooled_batch, loss, clip = 16, 64, "fde", 0.5


# 1 ---------------------------------------------------------------- GRU equivalence
torch.manual_seed(0)
F, H, B, T = 5, 16, 7, 10
gru, lin = torch.nn.GRU(F, H, batch_first=True), torch.nn.Linear(H, 2)
p = {"W_ih": gru.weight_ih_l0.T[None], "W_hh": gru.weight_hh_l0.T[None],
     "b_ih": gru.bias_ih_l0[None, None], "b_hh": gru.bias_hh_l0[None, None],
     "W_o": lin.weight.T[None], "b_o": lin.bias[None, None]}
x = torch.randn(1, B, T, F)
with torch.no_grad():
    ref = lin(gru(x[0])[0][:, -1])
    out = fc.forward(p, x)[0]
check("stacked GRU == torch.nn.GRU", torch.allclose(ref, out, atol=1e-5),
      f"max diff {float((ref - out).abs().max()):.2e}")

# 2 ---------------------------------------------- stacked training == separate training
g = torch.Generator().manual_seed(1)
P = {k: v.requires_grad_(True) for k, v in fc.init_params(2, 16, g, "cpu", zero_head=False).items()}
S = [{k: v[i:i + 1].detach().clone().requires_grad_(True) for k, v in P.items()} for i in range(2)]
optP = torch.optim.Adam(P.values(), lr=1e-2)
optS = [torch.optim.Adam(s.values(), lr=1e-2) for s in S]
ys = torch.tensor([300.0, 120.0])
for step in range(6):
    xb, yb = torch.randn(2, 8, 10, 5), torch.randn(2, 8, 2)
    l = fc.client_loss(fc.forward(P, xb), yb, ys)
    optP.zero_grad(); l.sum().backward(); fc.clip_per_client(list(P.values()), 0.5); optP.step()
    for i in range(2):
        li = fc.client_loss(fc.forward(S[i], xb[i:i + 1]), yb[i:i + 1], ys)
        optS[i].zero_grad(); li.sum().backward(); fc.clip_per_client(list(S[i].values()), 0.5); optS[i].step()
diff = max(float((P[k][i] - S[i][k][0]).abs().max()) for k in P for i in range(2))
check("stacked Adam + per-client clipping == separate training", diff < 1e-5, f"max diff {diff:.2e}")

# 3 ---------------------------------------------------------------- course frame
hd, v = 37 * math.pi / 180, 10 * 0.514444 * 60
X = np.zeros((2, 10, 5), np.float32)
X[0, :, 0], X[0, :, 1], X[0, :, 2] = v * math.sin(hd), v * math.cos(hd), 10
X[0, :, 3], X[0, :, 4] = math.sin(hd), math.cos(hd)
hd2 = 200 * math.pi / 180                                # slow vessel -> uses 3-min chord
X[1, :, 0], X[1, :, 1], X[1, :, 2] = 30 * math.sin(hd2), 30 * math.cos(hd2), 1.0
Y = np.stack([X[:, 0, 0] * 5, X[:, 0, 1] * 5], -1)
Xr, Yr, CVr = fc.course_frame(X, Y, Y.copy())
check("course frame: straight track -> pure along-track",
      np.allclose(Xr[:, :, 1], 0, atol=1e-3) and (Xr[:, :, 0] > 0).all() and np.allclose(Yr[:, 1], 0, atol=1e-2),
      f"cross max {np.abs(Xr[:, :, 1]).max():.1e}")
check("course frame: own COG becomes (sin, cos) = (0, 1)",
      np.allclose(Xr[0, :, 3], 0, atol=1e-5) and np.allclose(Xr[0, :, 4], 1, atol=1e-5))
arr, _ = synth()
Xr, Yr, CVr = fc.course_frame(arr["X"], arr["Y"], arr["CV"])
check("course frame preserves distances",
      np.allclose(np.hypot(*(Yr - CVr).T), np.hypot(*(arr["Y"] - arr["CV"]).T), rtol=1e-4)
      and np.allclose(np.hypot(*Xr[:, :, :2].transpose(2, 0, 1)), np.hypot(*arr["X"][:, :, :2].transpose(2, 0, 1)),
                      rtol=1e-4, atol=1e-3))

# 3b ------------------------------------------------------- physics baselines (DECISION_LOG D-25)
def circle_track(v_kn, w_deg_s, chi0_deg):
    """One window on an exact constant-turn (or straight) track, in the layout of preprocess.py."""
    v, w, chi0 = v_kn * fc.KN_MS, math.radians(w_deg_s), math.radians(chi0_deg)

    def pos(t):
        if abs(w) < 1e-12:
            return np.array([v * t * math.sin(chi0), v * t * math.cos(chi0)])
        return np.array([v / w * (math.cos(chi0) - math.cos(chi0 + w * t)),
                         v / w * (math.sin(chi0 + w * t) - math.sin(chi0))])
    X = np.zeros((1, 10, 5))
    for i in range(10):
        te = -(9 - i) * 60.0                     # end time of history step i (0 = now)
        X[0, i, :2] = pos(te) - pos(te - 60.0)
        X[0, i, 2] = v_kn
        X[0, i, 3], X[0, i, 4] = math.sin(chi0 + w * te), math.cos(chi0 + w * te)
    Y = pos(300.0)[None]
    CV = (v * 300.0 * np.array([math.sin(chi0), math.cos(chi0)]))[None]
    return X, Y, CV


X, Y, CV = circle_track(10, 0.3, 40)
e_ctrv = float(np.hypot(*(fc.physics_baseline(X, CV, "ctrv") - Y).T)[0])
e_cv = float(np.hypot(*(CV - Y).T)[0])
check("CTRV exact on a constant-turn track (CV is not)", e_ctrv < 0.5 and e_cv > 100,
      f"CTRV {e_ctrv:.2f} m, CV {e_cv:.0f} m")
Xs, Ys, CVs = circle_track(10, 0.0, 200)
check("straight track: CTRV == CV and linear fit exact",
      np.allclose(fc.physics_baseline(Xs, CVs, "ctrv"), CVs, atol=1e-3)
      and np.allclose(fc.physics_baseline(Xs, CVs, "linfit"), Ys, atol=1e-3))
Xl, Yl, CVl = circle_track(2, 0.5, 10)
check("CTRV falls back to CV at SOG <= 3 kn", np.allclose(fc.physics_baseline(Xl, CVl, "ctrv"), CVl))
arr, ves = synth()
Db = fc.Data(arr, ves, dev, baselines=("ctrv", "linfit"))
ok = bool(torch.equal(fc.errors(Db, None, 2), fc.errors(fc.Data(arr, ves, dev), None, 2)))
for b in ("ctrv", "linfit"):
    lo, hi = Db.rng[2]
    ref = np.hypot(*(fc.physics_baseline(arr["X"], arr["CV"], b) - arr["Y"]).T)[lo:hi]
    ok &= np.allclose(fc.errors(Db, None, 2, b).cpu().numpy(), ref, rtol=1e-4, atol=1e-2)
check("baseline errors via Data (rotated frame) == direct computation; CV path unchanged", ok)

# 4 ------------------------------------------------------- data, zero head, predict paths
arr, ves = synth()
D = fc.Data(arr, ves, dev)
g = torch.Generator(device=dev).manual_seed(2)
p0 = fc.init_params(1, 16, g, dev, zero_head=True)
for s in (1, 2):
    e_cv, e_0 = fc.errors(D, None, s), fc.errors(D, p0, s)
    check(f"zero-head model == CV baseline (split {s})", torch.allclose(e_cv, e_0, atol=1e-3),
          f"max diff {float((e_cv - e_0).abs().max()):.2e} m")
p1 = fc.init_params(1, 16, g, dev, zero_head=False)
for s in (1, 2):
    a1, aN = fc.predict(D, p1, s), fc.predict(D, fc.expand(p1, D.N), s)
    check(f"shared vs per-client prediction paths agree (split {s})", torch.allclose(a1, aN, atol=1e-5))
idx = D.sample_idx(torch.tensor([0, 2, 3], device=dev), 200, g)
ok = bool((D.client[idx] == torch.tensor([0, 2, 3], device=dev)[:, None]).all()) and int(idx.max()) < D.rng[0][1]
check("client sampling stays inside each client's training windows", ok)
vv = fc.val_errors(D, None)
check("vessel without validation windows -> NaN, excluded from val score",
      bool(torch.isnan(vv[3])) and not math.isnan(fc.val_score(D, vv)))
tab = fc.test_table(D, None)
check("test table counts add up", bool((tab[["n_straight", "n_turning", "n_slow"]].sum(1) == tab.n_test).all()))

# 5 ------------------------------------------------------- tiny end-to-end training runs
cfg = argparse.Namespace(arm="fedavg", frac=0.5, uniform=False, rounds=4, local_steps=3, hidden=16,
                         lr=1e-2, eval_every=2, batch=16, pooled_batch=64, pooled_steps=3,
                         loss="fde", clip=5.0)
best, curve = fc.train_global(D, cfg, g, torch.Generator().manual_seed(0), "synthetic-fedavg")
check("fedavg runs; 'equal' budget = rounds / frac", curve[-1]["round"] == 8 and best["fixed"]["round"] <= 4)
cfg.arm = "pooled"
best, curve = fc.train_global(D, cfg, g, torch.Generator().manual_seed(0), "synthetic-pooled")
check("pooled runs", len(curve) >= 2)
sel, curve, info = fc.train_personal(D, p0, 4, 1e-2, 3, 2, cfg, g, "synthetic-local")
check("local / fine-tune runs, selected val <= round-0 val per vessel",
      info["val_selected"] <= curve[0]["val"] + 1e-9)

# 6 ---------------------------------------------------------------- real data
if a.data:
    t0 = time.time()
    D = fc.Data.load(a.data, dev)
    print(f"loaded {a.data} in {time.time() - t0:.0f}s: {D.N} vessels, windows "
          f"{[D.rng[s][1] - D.rng[s][0] for s in range(3)]}, vessels with val {int(D.has_val.sum())}")
    g = torch.Generator(device=dev).manual_seed(0)
    p0 = fc.init_params(1, 64, g, dev, zero_head=True)
    for s in (1, 2):
        e_cv, e_0 = fc.errors(D, None, s), fc.errors(D, p0, s)
        check(f"real data: zero-head == CV (split {s})", torch.allclose(e_cv, e_0, atol=0.05),
              f"CV mean {float(e_cv.mean()):.1f} m" if s == 1 else "(test-split value not printed)")
    print("feature means (train, course frame):", dict(zip(fc.FEATURES, np.round(D.xm, 3))))
    print("residual RMS along/cross [m]:", np.round(D.ys, 1))
    cfg = argparse.Namespace(batch=64, pooled_batch=1024, loss="fde", clip=5.0)
    P = {k: v.requires_grad_(True) for k, v in fc.expand(p0, D.N).items()}
    opt = torch.optim.Adam(P.values(), lr=1e-3)
    if dev.type == "cuda":
        torch.cuda.synchronize()
    t0 = time.time()
    fc.local_steps(D, P, opt, torch.arange(D.N, device=dev), 10, cfg, g)
    if dev.type == "cuda":
        torch.cuda.synchronize()
    print(f"timing: 10 steps for all {D.N} vessels in {time.time() - t0:.2f}s")

print(f"\n{sum(results)}/{len(results)} checks passed")
sys.exit(0 if all(results) else 1)
