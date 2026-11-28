# Experiment protocol — vessel-level federated 5-min forecasting (NY Harbor AIS)

Fixed **before** any test-set result of the final pipeline (v2) was seen. Changes after that point must be reported as such.
Full audit trail: [DECISION_LOG.md](DECISION_LOG.md).

> **Disclosure (added 28 Nov 2026):** a smoke test of an earlier pipeline (v1) on 27 Nov 2026 printed
> test-split errors for CV, Local, FedAvg 25 % and FedAvg uniform (DECISION_LOG D-07), and the v2 redesign
> (D-08) was partly motivated by them. CV-baseline statistics on all windows, including test windows, were
> also seen when the baseline was chosen (D-06). Every selection in v2 uses validation data only. An untouched
> confirmatory replication is proposed in D-18.

## Data
- NOAA MarineCadastre AIS 2023, NY Harbor box (lat 40.35–41.00, lon −74.35 to −73.55), 5 Jun – 30 Jul (56 days).
- Splits are chronological and assigned by whole passages: train ≤ 9 Jul (weeks 1–5), validation 10–16 Jul (week 6), test 17–30 Jul (weeks 7–8). Passages crossing a boundary are discarded.
- Passage: SOG ≥ 1 kn, gaps ≤ 150 s, ended by ≥ 10 min stopped; ≥ 15 min long. Windows: 10 × 1-min history → displacement at +5 min, stride 1 min, resampled on a 60-s grid; windows containing a step faster than 50 kn are dropped.
- Clients: 969 vessels with ≥ 1 train and ≥ 1 test passage. **Sparse = 1–3 training passages (192)**, rich ≥ 4 (777).

## Model and inputs (identical for all learned arms)
- 1-layer GRU, 64 hidden units, linear head (≈ 14 k parameters).
- Course-aligned frame: along-track / cross-track relative to the AIS COG at forecast time (or the last 3-min track direction when SOG ≤ 3 kn or COG unknown). Inputs per step: along/cross step [m], SOG, sin/cos of COG relative to the reference course.
- Target: residual over constant speed/course extrapolation (CV); output head initialised at zero so every model starts at CV.
- Loss: mean Euclidean error (same as the reported metric). Adam, per-client gradient clipping at 5.
- Normalisation statistics from the pooled training split (in deployment: one secure-aggregation round).

## Arms
| Arm | Training | Selection (validation only) |
|---|---|---|
| CV | none | — |
| Local | one GRU per vessel, own data only | each vessel with validation data keeps its own best checkpoint (CV is a candidate); others use the best common round |
| Pooled | one GRU on all training windows (centralised reference) | best round, vessel-equal validation error |
| FedAvg C ∈ {25, 50, 100 %} | K local Adam steps per round, sample-count-weighted averaging | best round within the tuned budget R rounds (*fixed*) and within R/C rounds (*equal cumulative client updates*) |
| FedAvg 100 % uniform | as above, equal client weights (ablation) | as above |
| FedAvg + FT | selected global model fine-tuned per vessel (300 steps) | per-vessel, as Local |

## Hyper-parameters
- Tuned on validation with seed 0 only: lr ∈ {3e-4, 1e-3, 3e-3} (pooled, local), lr × K ∈ {5, 10, 20} (FedAvg, 100 %). Then frozen; FT uses the local lr.
- Fixed: hidden 64, batch 64 per client, evaluation every 10 rounds, pooled 50 steps × 1024 per round.
- **Amendment (28 Nov 2026, before any v2 test result):** stage-1 tuning (400 rounds) left FedAvg and pooled
  still improving at the end of the budget and FedAvg at the upper edge of its lr/K grid. Stage 1b added
  FedAvg lr {3e-3, 1e-2} × K {20, 40} and pooled lr {3e-3, 1e-2} at 1000 rounds, and local lr 1e-4.
  The round budget became part of each arm's tuned configuration (selection over stages 1 and 1b together).
- **Amendment 2 (28 Nov 2026, before any v2 test result):** stage 1b gave FedAvg lr 1e-2, K 20 (val 458.2 m,
  best round 830/1000; K 40 worse than K 20 at both lrs) with lr at the upper grid edge, and pooled lr 3e-3
  (434.6 m) still improving (best round 900/1000; at 1000 rounds pooled processes ~51 M training samples vs
  ~1.2 B for FedAvg). Stage 1c added FedAvg lr 3e-2 × K 20 and lr 1e-2 × K 10 at 1000 rounds, and pooled
  lr {1e-3, 3e-3} at 3000 rounds. **Pre-committed: the selection over stages 1, 1b and 1c is final**; any
  remaining grid-edge or late-best-round flag is reported as a limitation, not tuned further.
- **Frozen configuration (after stage 1c, validation, seed 0; CV 502.0 m):**
  FedAvg lr 1e-2, K 10, R 1000 (455.1 m, best round 880; lr 3e-2 collapsed after round 80; K 10 < 20 < 40);
  Local lr 3e-4 (463.8 m); Pooled lr 1e-3, R 3000 (430.7 m).
  Limitations: pooled's best round was the last one (3000/3000; +2000 rounds gained only 3.9 m), so pooled
  is a slightly conservative centralised reference; FedAvg K 5 was not tried at lr 1e-2.
- Final runs: seeds 1–5.

## Outcomes and analysis
- Primary: per-vessel mean final displacement error at +5 min [m] on the test split; vessels weighted equally; per-vessel errors averaged over seeds.
- Primary contrast: FedAvg − Local, paired by vessel, separately for sparse and rich; 95 % CI by bootstrapping vessels (10 000 resamples); share of sparse vessels improved.
- Secondary: all arms vs CV; straight / turning / low-speed windows; MB exchanged; FedAvg + FT; uniform weighting.
- Sensitivity: excluding sailing/pleasure craft (68 % of the sparse group); results by vessel type.
- Decision rule from the feasibility study: a FedAvg gain over Local that does not also beat CV limits the operational case for FL.

## Status after the final runs (added 28 Nov 2026, after the test results; see DECISION_LOG D-16 to D-18)
- **Primary result (recorded before any post-hoc analysis):** on sparse vessels, FedAvg (sample-count weights)
  beats Local (−35 to −41 m, CIs exclude 0) but not CV (+10 to +16 m, CIs include 0). **The decision rule is not
  met** for the pre-specified FedAvg. Pooled does not beat CV on sparse vessels either (−6 m, CI includes 0).
- **Secondary:** FedAvg with uniform weights beats CV on sparse vessels (−24.5 m [−42.2, −11.5]). This is
  hypothesis-generating only: it is an ablation, it was not tuned separately, and it also looked favourable in the v1 smoke test.
- **Post-hoc analyses (declared after the results; descriptive, unadjusted CIs):** P1 window-weighted metric,
  P2 sailing/pleasure × sparse/rich against CV and Local, P3 vessels with vs without validation windows,
  P4 direct contrasts for statements in the discussion (`scripts/posthoc.py` → `results/posthoc.md`).
  They are reported in a separate, clearly labelled section and never replace the primary analysis.
  Results are summarised in DECISION_LOG D-19. The primary verdict holds under window weighting.
