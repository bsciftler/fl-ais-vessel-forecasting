# Decision log: Idea 1, vessel-level federated 5-min forecasting (NY Harbor AIS)

This is a chronological record of every design, tuning and analysis decision. For each one it gives the reason and **what results had been seen at the time**.
Times are UTC, taken from the session transcript and the VM logs. The pre-specified protocol is [EXPERIMENT_PROTOCOL.md](EXPERIMENT_PROTOCOL.md). This log is the audit trail behind it.

**Rule for future entries:** add an entry *before* acting on a decision. Never edit a past entry; correct it with a new one.

## Exposure summary: what had been seen before each stage

| Stage | Test-split results seen? |
|---|---|
| Cohort audit, preprocessing (D-04 to D-06) | Only statistics of the CV baseline (no parameters to fit), computed on all windows together with the test windows |
| **Smoke test of pipeline v1 (D-07)** | **Yes.** Test errors of CV, Local, FedAvg 25 % and FedAvg uniform (v1 design, 20–80 rounds) |
| Redesign v2 and protocol (D-08, D-09) | The smoke-test numbers above, nothing from v2 |
| Tuning stages 1, 1b, 1c (D-11 to D-14) | No. Selection used validation only. The tuning runs also wrote test CSVs to `runs_tune/*/per_vessel_*.csv`; **these have not been opened and must not be** |
| Final runs (D-16) | Read for the first time on 28 Nov 12:14 (`results/fl_summary.md`) |
| Post-hoc analyses (D-17) | Declared after the final results were seen |

---

## D-01 · 27 Nov 10:51 · Research question and design
- **Decision:** Idea 1 of `Seatific_Feasibility.md`: does federated learning help vessels with little local training history?
  - Each vessel is a client, and the model predicts displacement 5 minutes ahead.
  - The arms are CV, Local GRU, Pooled GRU, and FedAvg at 25, 50 and 100 % participation.
  - Results are reported at a fixed number of rounds and at equal cumulative client updates.
  - The analysis uses vessel-equal paired differences with a vessel bootstrap.
- **Why:** this was the design recommended by the feasibility study.
- **Seen:** nothing.

## D-02 · 27 Nov · Data source and period
- **Decision:** NOAA MarineCadastre AIS, 2023 daily files, NY Harbor box (lat 40.35–41.00, lon −74.35 to −73.55), 5 Jun – 30 Jul 2023 (56 days).
- **Why:**
  - The 2024 files are listed by NOAA but return 404.
  - Eight weeks allows a 5 / 1 / 2-week split by whole passages.
  - Summer gives the most traffic, including leisure craft.
- **Seen:** nothing.

## D-03 · 27 Nov 11:28 · Compute environment
- **Decision:** all processing and training runs on the GCP VM `prompt-sensitivity` (4× NVIDIA L4, torch 2.15.0+cu132). Nothing runs on the author's Mac.
- **Why:** this was the author's instruction, for speed and reproducibility.
- **Scientific impact:** none.

## D-04 · 27 Nov ~11:37 · Cohort definition (audit)
- **Decision: passages and splits**
  - A passage is a run of fixes with SOG ≥ 1 kn and gaps ≤ 150 s, ended by ≥ 10 min stopped, and at least 15 min long.
  - Splits are chronological by whole passage: train ≤ 9 Jul, validation 10–16 Jul, test 17–30 Jul. Passages that cross a boundary are discarded.
- **Decision: vessel groups**
  - Sparse vessels have 1–3 training passages; rich vessels have 4 or more.
  - A vessel is eligible if it has at least 1 training and at least 1 test passage.
- **Why:**
  - Splitting by whole passage prevents the same trip appearing in more than one split.
  - The sparse threshold gives a sparse group big enough for vessel-level CIs.
- **Result (counts only):**
  - 16.99 M fixes and 3,441 MMSIs.
  - 969 eligible vessels: 192 sparse and 777 rich.
  - Proceed (go).
- **Noted at the time:** 130 of the 192 sparse vessels are sailing/pleasure craft. This confound is handled by a pre-specified sensitivity analysis.

## D-05 · 27 Nov · Windows and quality control
- **Decision:**
  - Windows are 10 one-minute history steps followed by a +5 min target, on a 60-s grid with a 1-min stride.
  - Windows containing a step faster than 50 kn are dropped.
  - Vessels left without training or test windows after quality control are dropped and the clients re-indexed.
- **Why:** to remove AIS position jumps, and so that every client can be both trained and evaluated.

## D-06 · 27 Nov ~11:52 · Motion categories and choice of baseline
- **Decision: motion categories**
  - "Turning" means a direction change of more than 30° between the 3-min chord at the end of the history and the 3-min chord at the end of the horizon.
  - Low-speed windows (SOG ≤ 3 kn) form a separate category.
  - The first definition labelled 54.6 % of windows as turning, including 80 % of windows at ≤ 1 kn. That reflects GPS jitter, not manoeuvring.
- **Decision: baseline**
  - The CV baseline extrapolates SOG and COG. Alternatives were last step × 5 and the 3-min mean velocity.
- **Seen:** CV error statistics over **all windows, including the test windows**:
  - mean 584 m and median 317 m;
  - by vessel type and motion category;
  - for the alternative baselines: last step 360 m and 3-min velocity 440 m (medians).
- **Deviation note:** the baseline was chosen with test windows in view.
  - CV has no fitted parameters.
  - Picking the strongest baseline makes the comparison harder for learned models, not easier.
  - Report this in Methods.

## D-07 · 27 Nov 12:01 · Smoke test of pipeline v1: **test-split results seen** ⚠
- **Pipeline v1:**
  - geographic (east/north) frame;
  - target = residual over CV, centred and standardised;
  - MSE loss and a randomly initialised head;
  - 20 rounds for local models and 80 rounds for FedAvg 25 %;
  - errors on the test split printed during training.
- **Seen (test split, vessel-equal, 1 seed):**

  | Arm | All (m) | Sparse (m) | Rich (m) |
  |---|---|---|---|
  | CV | 463.0 | 429.3 | 471.3 |
  | Local | 499.2 | 613.4 | 470.9 |
  | FedAvg 25 % | 499.9 | 497.5 | 500.5 |
  | FedAvg uniform | 476.9 | 464.8 | 479.9 |

  Every learned arm was worse than CV.
- **Deviation:** a smoke test should only have checked that the code runs, on validation data. Printing test errors broke the separation between design and evaluation. **Disclose in the paper.**

## D-08 · 27 Nov 12:03 → 28 Nov · Redesign to pipeline v2 (partly motivated by D-07)
- **Decision:**
  1. A course-aligned frame: along- and cross-track relative to COG, or relative to the 3-min chord when SOG ≤ 3 kn or COG is unknown.
  2. An uncentred residual over CV, with the output head initialised at zero so that every model starts exactly at CV.
  3. Loss = mean Euclidean error, the same as the reported metric.
  4. Per-client gradient clipping at 5.
  5. Per-vessel early stopping for Local and fine-tuning, with CV (round 0) as a candidate; vessels without validation windows use the best common round.
  6. Pooled training with 50 steps × 1024 per round.
  7. Errors on the test split are computed only after selection and are never printed during training.
  8. Correctness tests (`scripts/test_fl.py`).
- **Why:**
  - Learned models should never start worse than the physics baseline, and the loss should optimise the metric that is reported.
  - The v1 Local models overfit, with errors rising between rounds 10 and 20.
  - These are standard choices and were made without trying alternatives on the test set. v2 was never compared with v1 on any split.
- **Risk:** the redesign was triggered by test results.
  - Mitigation: from here on, every selection uses validation only.
  - **The definitive mitigation is an untouched replication (D-18).**

## D-09 · 27–28 Nov (before any v2 test result) · Pre-specified protocol written
- **Decision:** `EXPERIMENT_PROTOCOL.md` fixes the data, model, arms, selection rules, hyperparameter grid, outcomes, primary contrast, sensitivity analyses and the decision rule.
  - The decision rule: a FedAvg gain over Local that does not also beat CV limits the operational case for FL.
- **Correction (28 Nov, this log):** the protocol said it was fixed "before any test-set result is seen". That is accurate for pipeline v2 only, because of D-07. The wording has been corrected in the protocol.

## D-10 · 28 Nov 08:01 · Correctness verified
- **Result:** `test_fl.py` passed 17/17 checks on synthetic and real data. These include:
  - the stacked GRU equals `torch.nn.GRU`;
  - batched Adam with per-client clipping equals training each client separately;
  - the zero-head model reproduces CV exactly on the validation and test splits;
  - the frame transform preserves distances.
- **Facts recorded:** 603 of 969 vessels have validation windows, and 13,762 model parameters.

## D-11 · 28 Nov ~07:59 · Tuning stage 1 (validation only, seed 0)
- **Decision:**
  - Grid: lr ∈ {3e-4, 1e-3, 3e-3} for pooled and local; lr × K ∈ {5, 10, 20} for FedAvg at 100 %; 400 rounds.
  - Tuning metric for Local: validation error at the best common round, not the per-vessel selection. The per-vessel selection is optimistic and favours noisy settings.
- **Result:** FedAvg was at the edge of its lr/K grid and still improving at round 390/400; pooled was still improving at round 400/400.

## D-12 · 28 Nov ~08:00 · Amendment 1: tuning stage 1b
- **Decision:** add FedAvg lr {3e-3, 1e-2} × K {20, 40} at 1000 rounds, pooled lr {3e-3, 1e-2} at 1000 rounds, and local lr 1e-4. The round budget becomes part of each arm's tuned configuration.
- **Why:** the stage-1 grid did not bracket the optimum.
- **Seen:** validation results only.

## D-13 · 28 Nov 09:13 · Amendment 2: tuning stage 1c, the last one (pre-committed)
- **Stage 1b results:**
  - FedAvg: lr 1e-2 with K 20 gave 458.2 m. The lr was at the upper edge, and K 40 was worse than K 20 at both learning rates.
  - Pooled: lr 3e-3 gave 434.6 m, best at round 900/1000, still improving.
  - At 1000 rounds, pooled sees about 51 M training samples against about 1.2 B for FedAvg.
- **Decision:** add FedAvg lr 3e-2 × K 20, FedAvg lr 1e-2 × K 10 at 1000 rounds, and pooled lr {1e-3, 3e-3} at 3000 rounds.
- **Pre-commitment:** the selection after stage 1c is final. Any remaining flag is reported as a limitation.

## D-14 · 28 Nov 09:48 · Hyperparameters frozen
- **Frozen** (validation; CV 502.0 m):

  | Arm | Setting | Validation error (m) | Notes |
  |---|---|---|---|
  | FedAvg | lr 1e-2, K 10, R 1000 | 455.1 | best round 880; lr 3e-2 peaked at round 80; K 10 < 20 < 40 |
  | Local | lr 3e-4 | 463.8 | |
  | Pooled | lr 1e-3, R 3000 | 430.7 | |

- **The same settings apply to:**
  - every FedAvg variant (25, 50 and 100 % participation, and uniform weighting). **Uniform FedAvg was not tuned separately.**
  - fine-tuning, which uses the local lr of 3e-4 for 30 rounds × 10 steps.
- **Limitations recorded:**
  - Pooled's best round was its last (3000/3000; the extra 2000 rounds gained 3.9 m), so pooled is a slightly conservative centralised reference.
  - K = 5 was not tried at lr 1e-2.

## D-15 · 28 Nov 10:06 · Final runs launched
- **Decision:** 31 jobs (CV, plus 6 arms × seeds 1–5), written to the new folder `runs_final`, with `tuned_used.json` archived alongside.
- **Selection rules:**
  - *Fixed:* best validation round within R.
  - *Equal:* best validation round within R / participation fraction.
- **Seen:** nothing until all jobs had finished at about 12:00.

## D-16 · 28 Nov 12:14 · Primary result read and interpreted (recorded before any post-hoc analysis)
- **Primary contrast: FedAvg − Local on sparse vessels.** FedAvg is better (fixed rounds):

  | FedAvg participation | Difference (m) | 95 % CI |
  |---|---|---|
  | 25 % | −41.3 | [−69.0, −14.7] |
  | 50 % | −39.6 | [−70.0, −11.7] |
  | 100 % | −34.9 | [−66.3, −7.0] |

- **Decision rule.** FedAvg − CV on sparse vessels:
  - 25 %: +9.6 m [−10.8, +26.3]
  - 100 %: +16.1 m [−9.2, +36.2]

  **The pre-specified FedAvg does not beat CV for sparse vessels.** The decision rule therefore limits the operational case for FL with sample-count weighting.
- **Context:**
  - Pooled does not beat CV for sparse vessels either: −6.0 m [−33.3, +12.6].
  - Local is worse than CV for sparse vessels: +50.9 m.
- **Secondary, pre-specified ablations and personalisation:**
  - FedAvg with uniform weights, sparse vessels:
    - vs CV: −24.5 m [−42.2, −11.5], better for 66 % of vessels;
    - vs Local: −75.5 m.
  - FedAvg + fine-tuning, all vessels:
    - vs Local: −21.6 m [−27.8, −15.6], better for 73 % of vessels;
    - vs CV: −55.3 m.
  - Participation rate 25, 50 or 100 %: results within about 6 m of each other; 25 % uses about one sixth of the bytes.
  - Equal-updates selection gives the same conclusions as fixed rounds.
- **Interpretation rule adopted:** the uniform-weighting result is a **secondary, hypothesis-generating** finding.
  - It is an ablation, it was not tuned separately, and it was favourable in the v1 smoke test (D-07) too.
  - It is not described as confirming FL until it has been replicated (D-18).

## D-17 · 28 Nov 12:17 · Post-hoc analyses declared (after results)
- **Script:** `scripts/posthoc.py`; output `results/posthoc.md`. It is labelled post-hoc and descriptive, with unadjusted CIs.

| ID | Analysis | Why it is needed |
|---|---|---|
| P1 | Window-weighted error (every forecast counts equally) | The primary metric weights vessels equally, and that favours uniform client weighting by construction. This shows whether the conclusion holds from a traffic operator's point of view. |
| P2 | Sparse and rich vessels × sailing/pleasure versus other types, against CV and Local, with CIs | The pre-specified sensitivity analysis only compared against Local. The decision rule needs the comparison against CV. |
| P3 | Vessels with and without validation windows | Tests the explanation that Local fails on sparse vessels because they cannot stop training early on their own data. |
| P4 | Direct paired contrasts behind statements in the discussion: uniform vs sample-weighted, uniform vs pooled, fine-tuning vs pooled, value of fine-tuning, participation rate | Statements in the paper need their own paired CIs, not differences between two group means. |

- **Also recorded:** SHA-256 hashes of the data and code, `pip freeze` and the GPU list, in `results/provenance/`.

## D-18 · Open: confirmatory replication (proposed, not yet adopted)
- **Proposal:** a new 8-week period that has never been downloaded (for example 2023-08-07 to 2023-10-01, same harbour), or a second port.
  - Same code, same split rules, same frozen hyperparameters (D-14), no tuning.
  - Primary hypotheses fixed in advance:
    - (H1) FedAvg with sample weighting at 25 % participation − CV < 0 on sparse vessels;
    - (H2) FedAvg with uniform weighting − CV < 0 on sparse vessels.
- **Must be written into the protocol, dated and frozen before any replication data is downloaded.**
- **Why:** it is the only full remedy for D-06 and D-07, and for selecting the uniform-weighting finding after seeing the results.

## D-19 · 28 Nov ~12:30 · Post-hoc results (P1 to P4) read: descriptive, unadjusted
- **Provenance:** recorded in `results/provenance/`, written 12:27:56 UTC.
  - 56 daily files.
  - SHA-256 hashes of `windows.npz` (84b4e371…), `vessels.csv` (d866fcee…), `tuned.json` and all scripts.
  - `pip freeze`, 4× L4, torch 2.15.0+cu132.
- **P1, window-weighted metric.** The ranking changes; the primary conclusion does not.
  - **What the metric is made of:** ferries are 41 % of test windows and towing 29 %. Sailing/pleasure craft are 438 vessels but only 8 % of windows.
  - **All vessels, against Local:**

    | Arm | Window-weighted difference (m) | 95 % CI |
    |---|---|---|
    | FedAvg with sample weights | +37 to +44 (worse) | excludes 0 |
    | FedAvg with uniform weights | +76.3 (worse) | [+54.1, +100.2] |
    | Pooled | −21.2 | [−37.5, −5.2] |
    | FedAvg 25 % + fine-tuning | −12.8 | [−21.2, −4.6] |

  - **Sparse vessels, against CV:**

    | Arm | Window-weighted difference (m) | 95 % CI |
    |---|---|---|
    | FedAvg 25 % | +4.1 | [−1.5, +11.0] |
    | FedAvg 100 % | +8.4 | [+1.7, +17.1] |
    | FedAvg with uniform weights | −13.8 | [−18.0, −10.3] |

    **The decision-rule verdict (D-16) does not change when forecasts rather than vessels are weighted.**
- **P2, sailing/pleasure versus other types**, differences against CV, vessel-equal:

  | Group | FedAvg, sample weights | FedAvg, uniform weights | FedAvg + fine-tuning | Pooled |
  |---|---|---|---|---|
  | Sparse sailing/pleasure (130) | +19 to +27 (CIs include 0) | −25.9 [−51.5, −7.2] | — | — |
  | Sparse other types (62) | −6 to −10 (CIs include 0) | −21.8 [−30.1, −14.2] | −20 to −21 (CIs exclude 0; 69–73 % improved) | −11.8 [−20.7, −3.4] |
  | Rich sailing/pleasure | — | — | — | — |

  - For rich sailing/pleasure craft, Local ≈ CV (+1.4 m): even with plenty of data, a vessel's own model does not beat CV for leisure craft.
  - For sparse vessels of other types, the pre-specified FedAvg + fine-tuning arm does beat CV. This is a post-hoc subgroup result.
- **P3, vessels with and without validation windows:**
  - Sparse vessels: 62 with, 130 without. **These counts equal the pleasure/other split by coincidence; the sets differ but overlap heavily (confounded).**
  - **Local vs CV:**
    - sparse with validation windows: +7.8 [−2.9, +19.3];
    - sparse without: +71.5 [+36.5, +110.4];
    - rich without: +8.3 m, against −82.1 m for rich with.
  - **FedAvg 25 % vs Local on sparse vessels:**
    - without validation windows: −60.7 [−100.8, −24.0];
    - with validation windows: −0.7 [−25.7, +23.7].
  - **Interpretation:** FedAvg's advantage over Local on sparse vessels comes almost entirely from vessels where Local cannot stop early on its own data. It is a regularisation effect against a weak local baseline, which is why CV is the right comparator (D-16).
- **P4, direct contrasts.** Difference = first arm − second arm; negative favours the first arm.

  | Contrast | Vessel-equal | Window-weighted |
  |---|---|---|
  | Uniform − sample-weighted FedAvg, all vessels | −15.9 [−20.2, −11.6] | +39.1 [+27.1, +51.0] |
  | Uniform − sample-weighted FedAvg, sparse vessels | −40.6 | — |
  | Uniform FedAvg − Pooled, sparse vessels | −18.5 [−28.0, −6.7] | −8.8 [−13.1, −5.5] |
  | FedAvg 25 % + fine-tuning − Pooled, all vessels | −6.3 [−10.7, −1.8] | +8.3 [−1.4, +17.9] |
  | FedAvg 25 % + fine-tuning − Pooled, sparse vessels | +12.2 [+0.9, +24.6] | — |
  | Fine-tuning effect (FedAvg 25 % + FT − FedAvg 25 %), rich vessels | −31.0 | — |
  | Fine-tuning effect (FedAvg 25 % + FT − FedAvg 25 %), sparse vessels | −3.5 [−12.3, +5.6] | — |
  | FedAvg 25 % − FedAvg 100 %, all vessels | −2.4 [−3.8, −0.7] | +7.0 [+4.6, +9.5] |

  - **The weighting is a trade-off between who benefits:** uniform weighting helps vessels with little data and hurts high-traffic vessels.
  - **Personalised FL roughly matches pooling** without moving the data:
    - better per vessel;
    - no detectable difference per forecast (CI includes 0);
    - worse for sparse vessels.
  - **Fine-tuning helps only vessels with data.**
  - **Participation rate makes no practical difference** (a few metres either way).
- **Equal-updates selection:** same conclusions; numbers within about 2 m.
- **Paper framing adopted (from these results):**
  1. Primary result: the pre-specified FL does not beat CV for vessels with little data.
  2. The apparent advantage over Local comes from regularisation where early stopping is impossible.
  3. The client weighting decides whose traffic the shared model serves.
  4. Personalised FL roughly matches pooled training fleet-wide while the data stays on board.

  Items 2 to 4 are labelled post-hoc or secondary.

## D-20 · Reserved for the replication decision (see D-18)

## D-21 · 28 Nov · Requirement: a reproducible, easy-to-rerun and editable package
- **Requirement (author):** the final results must be easy to replicate: download, run, done. The pipeline must also be editable for new studies.
- **Decision:** add an orchestration layer around the unchanged analysis code.
  - `reproduce.sh` runs every stage: setup, download, audit, preprocess, verify, test, tune, train, analyze, posthoc, compare and provenance. Each stage can be resumed.
  - `config/nyh_2023.env` holds every study setting. Any of them can be overridden from the environment.
  - `config/tuned_nyh_2023.json` is the frozen hyper-parameter file, identical to `runs_final/tuned_used.json`.
  - `requirements-lock.txt` pins the exact packages of the original run (from `pip freeze`).
  - `scripts/tune_all.sh` runs tuning stages 1, 1b and 1c.
  - `scripts/compare_results.py` compares a reproduction with `results/fl_summary.md` number by number. The tolerance is 5 m, because GPU training is not bit-for-bit deterministic.
  - The README, and a `.gitignore` that keeps `runs_final/` (12 MB of original per-vessel results) so the results can be re-analysed without retraining.
  - The historical VM install bundles moved to `archive/vm_bundles/`.
- **Changes to existing scripts (orchestration only; defaults identical, results unaffected):**
  - `download_ais_nyh.sh`: the box and output folder can be set from the environment.
  - `gpu_queue.sh`: an `NGPU` override, a CPU fallback and a `PY` override.
  - The analysis scripts (`fl_core.py`, `train_fl.py`, `preprocess.py`, `cohort_audit.py`, `analyze.py`, `posthoc.py`, `select_hparams.py`, `test_fl.py`) are **unchanged**. Their SHA-256 hashes match `results/provenance/sha256.txt`.
- **Validation plan:** run the package end to end on the VM in a fresh folder.
  1. `verify` must reproduce the data hashes exactly.
  2. `compare` must agree with the original results within the tolerance.
  3. Re-analysing `runs_final` must reproduce `results/fl_summary.md` exactly.
- **Still open:**
  - a public archive (GitHub + Zenodo DOI);
  - the licence;
  - the citation;
  - adding the files that are still only on the VM: `results/audit_8wk/`, `work/preprocess_log.txt` and `work/cv_check.txt`.

## D-22 · 28 Nov · Archive, licences, citation
- **Decisions (author):**
  - Version the package with git in a **private** GitHub repository until submission. Make it public at submission and link it to Zenodo for a DOI.
  - Licences: code under MIT; results and documents under CC BY 4.0.
  - Citation author: Bekir Sait Ciftler.
- **Kept out of the repository:**
  - the raw and processed data (recreated by `reproduce.sh`);
  - `Seatific_Feasibility.md`, which also describes unpublished Ideas 2–3;
  - `GCP_GUIDE.md`, which holds account-specific cloud details.
- **Redaction:** in the logs under `runs_final/logs/`, the VM home folder in Python warning paths was replaced by `~/`. No result values were changed; the originals remain on the VM.

## D-23 · 28 Nov · Target journal and pre-submission work (proposed; awaiting author confirmation)
- **Proposal:**
  - Target the **Journal of Navigation**, with Ocean Engineering as an optional stretch via a separate multi-port benchmark paper. Maritime Policy & Management is not recommended for this manuscript.
  - The reasoning is in `paper/PAPER_GUIDE.md`. That file is git-ignored because it is private planning.
- **Pre-submission work proposed:**
  - R1: pre-registered replication (D-18).
  - R2: CTRV and 3-min linear-fit baselines, **to be defined in the R1 pre-registration before they are computed on any data**. On the original data they are reported as baselines added after the results.
  - R3: a reproducible figures stage.
  - R4: literature verification.
- **Seen:** all results up to D-19; no replication data.

## D-24 · 28 Nov · Publication strategy confirmed (author)
- **Paper A (this study):**
  - Target the **Journal of Navigation**. This confirms D-23.
  - Required before submission:
    - R1: pre-registered replication on untouched weeks;
    - R2: CTRV and 3-min linear-fit baselines, defined in the R1 pre-registration;
    - R3: a reproducible figures stage;
    - R4: literature verification.
  - Target: submission within about 2 weeks.
  - **Not included:** a +10 min horizon (R5), FedProx and personalised FL variants. These are kept in reserve for the review.
- **Paper B (follow-up, later):** a multi-port FL benchmark (2–3 ports, FL variants) for Ocean Engineering. It must use new results only and cite Paper A.
- **Not this manuscript:** Maritime Policy & Management (scope) and Seatific (no Scopus/WoS indexing found; it would use up the result).

## D-25 · 28 Nov · Additional physics baselines (R2): definitions fixed before any computation
- **Why:** Journal of Navigation reviewers will expect a turn-aware kinematic baseline. Turns dominate the error (CV: 891 m on turns vs 316 m straight).
- **CTRV (constant turn rate and velocity):**
  - **Speed and heading:** the SOG at forecast time, and the COG at forecast time as initial heading χ0. The speed is scaled by |(sin, cos)| of the interpolated COG, exactly as in CV, so CTRV reduces to CV when the turn rate is zero.
  - **Turn rate:** ω = wrap(h2 − h1) / 180 s. Here h1 and h2 are the directions of the two most recent non-overlapping 3-min track chords (minutes −6 to −3 and −3 to 0). For a circular track this estimate is exact.
  - **Fall-back to CV (ω = 0)** if COG is unknown, if SOG ≤ 3 kn, or if either chord is shorter than 50 m.
  - **Limit:** |ω| is clipped to 1°/s.
  - **Prediction over T = 300 s:** east = v/ω·(cos χ0 − cos(χ0 + ωT)), north = v/ω·(sin(χ0 + ωT) − sin χ0).
- **Linear fit (linfit):** the least-squares velocity through the last 4 positions (minutes −3 to 0) × 5 min. In terms of the one-minute steps s1, s2 and s3 (oldest first), the prediction is 1.5·s1 + 2·s2 + 1.5·s3.
- **Seen beforehand:**
  - CTRV: never computed on these data.
  - Linfit: a related 3-min mean-velocity baseline was seen in the D-06 diagnostic (median 440 m vs CV 317 m, all windows).
- **Use:**
  - **Original study:** reported as *baselines added after the results*, next to CV. The pre-specified decision rule (vs CV) is not changed.
  - **Replication (R1):** pre-registered. The "physics reference" is whichever of CV, CTRV and linfit has the lowest vessel-equal *validation* error.
- **Code:** `fl_core.physics_baseline`, train_fl arms `ctrv` and `linfit`, and tests in `test_fl.py`. Existing arms are unaffected.

## D-26 · 28 Nov · R2 implemented (code only; nothing computed on data yet)
- **`fl_core.py`:**
  - `physics_baseline()` follows the definitions in D-25 exactly.
  - `Data(..., baselines=(...))` computes the requested baselines before the course-frame rotation and rotates them like CV.
  - `errors`, `val_errors` and `test_table` take a `base` argument. The default is `"cv"`, so every existing call behaves as before.
- **`train_fl.py`:** new arms `ctrv` and `linfit` (training-free, like `cv`). The meta file records the baseline's own validation error as `baseline_val`.
- **`run_all.sh`:** adds the two jobs. On an existing runs folder only the new arms run; finished runs are skipped.
- **`analyze.py` and `posthoc.py`:** order the new labels. Like CV, the new baselines have no seeds.
- **`test_fl.py`:**
  - 4 new checks:
    - CTRV is exact on a constant-turn track, where CV errs by more than 100 m;
    - on a straight track CTRV equals CV and the linear fit is exact;
    - CTRV falls back to CV at SOG ≤ 3 kn;
    - baseline errors computed through `Data` (rotated frame) match a direct computation, and the CV path is unchanged.
  - Hygiene: the real-data check no longer prints the CV mean on the test split, only on the validation split. This matters before the replication.
- **Provenance:** the hashes of the scripts behind the original results are in `results/provenance/sha256.txt` (commit e1965c8). The original `results/fl_summary.md` stays as recorded. Results including the new baselines go to a separate file.

## D-27 · 28 Nov · Figures (R3)
- **What:**
  - `scripts/figures.py` and a `figures` stage in `reproduce.sh`.
  - **Figures 3–6** (motion categories, forest plot, weighting trade-off, communication vs accuracy) are drawn **only from the Markdown result tables**: `fl_summary.md` and `posthoc.md`.
    - Every plotted number and interval is therefore the one reported in the text. No new statistics.
    - `--extra-summary` adds arms missing from the main summary (CTRV, linear fit) without replacing any existing numbers. The bootstrap stream in `analyze.py` changes when arms are added, so the reported CIs always come from the original file.
  - **Figure 1:** density of AIS fixes, from the filtered daily files.
  - **Figure 2:** the set-up diagram, drawn in TikZ in the manuscript.
- **Design rules:**
  - print-safe, because print is greyscale unless paid: every series also differs by marker shape or fill;
  - at most 3 hues from a validated palette, grey for the physics baselines;
  - single y-axis; 127 mm text width; serif fonts; PDF for the draft, TIFF on request.
- **Environment:** matplotlib added to the requirements. Its version is recorded by the provenance stage.

## D-28 · 30 Nov · R2 results read (CTRV and linear fit on the original study; post-hoc baselines)
- **How it was run:** by Claude over SSH on the VM, at low priority (`nice -n 19`, idle I/O) in its own tmux session. It ran next to another project's CPU simulation and did not touch it.
  - Package checks on the way:
    - re-analysis of `runs_final` reproduced `results/fl_summary.md` exactly (312 numbers, largest difference 0.0 m);
    - `windows.npz` and `vessels.csv` hashes are identical to the original run;
    - `test_fl.py` passed 21/21.
- **Results** (test, vessel-equal, metres; validation in brackets):

  | Baseline | All | Sparse | Straight | Turning | Low-speed | Validation |
  |---|---|---|---|---|---|---|
  | CV | 463.0 | 429.3 | 316.0 | 891.5 | 387.5 | (502.0) |
  | CTRV | 573.1 | 540.8 | 506.3 | 921.1 | 387.5 | (620.5) |
  | Linear fit | 585.8 | 536.2 | 381.2 | 1171.1 | 505.7 | (645.4) |

  - CTRV vs CV on sparse vessels: +60.7 m [+30.1, +93.6].
- **Interpretation:**
  - CV is the strongest training-free baseline, on validation and on test, and even on turning windows.
  - CTRV equals CV on low-speed windows (its designed fall-back), which confirms the implementation.
  - Extrapolating the recent turn rate for 5 min overshoots, because harbour turns rarely persist that long.
  - The comparisons in the paper therefore stay against CV. The validation-based choice of physics reference pre-registered for R1 would also pick CV here.
- **Not done, deliberately:** no re-tuning of CTRV (damping, rate limits) after seeing these test results. A damped turn model is noted as possible future work only.
- **Files:**
  - `results/with_baselines/fl_summary.md` (the original arms keep their numbers; CIs for those arms are taken from `results/fl_summary.md`);
  - `runs_final/ctrv/`, `runs_final/linfit/`;
  - `results/figures/` (D-27).

## D-29 · 30 Nov · Replication R1 pre-registered and frozen
- **Author's instruction (30 Nov):** "utilize this VM yourself and make sure this paper is ready for writing with all results, you can run longer runs as well."
  - Claude therefore wrote and froze the pre-registration without a separate review of its text by the author. The author can review it after the fact; any later change would be a logged deviation.
- **Frozen at git tag `prereg-r1`:**
  - `PREREGISTRATION_R1.md`;
  - `config/nyh_2023_rep.env` (7 Aug – 1 Oct 2023, same box and splits; frozen hyper-parameters; seeds 1–5);
  - `scripts/prereg_r1.py`: hypotheses H1–H4, physics reference chosen on validation, 95 % vessel-bootstrap CI decision rule, Holm adjustment over H1–H4 at family-wise α = 0.025;
  - a `prereg` stage in `reproduce.sh`.
- **Code check before the freeze:** `prereg_r1.py` was run on the original runs only (`results/prereg_codecheck_original.md`). It reproduces the published estimates: H1 +9.6, H2 −24.5, H3 +39.1, H4 −21.6 m.
- **Seen:** no replication-period data exists. Checked on the VM (56 files, 5 Jun – 30 Jul only) and on the author's computer (June files only).
- **Next:** download and run the replication on the VM at low priority. Results are recorded in a new entry before any interpretation.

## D-30 · 30 Nov · References verified (R4); appendix tables; cohort details
- **References verified against their source pages:**

  | Reference | Verified details |
  |---|---|
  | Capobianco et al. 2021 | IEEE TAES 57(6), 4329–4346, doi 10.1109/TAES.2021.3096873 |
  | Wang et al. 2019 | arXiv:1910.10252, six authors |
  | Zheng et al. 2024 (E-FVTP) | Computer Engineering 50(2), 298–307 (in Chinese); authors from CNKI mirror records |
  | Alizadeh, Alesheikh & Sharif 2021 | J. Navigation 74(1), 156–174, doi 10.1017/S0373463320000442 |
  | Nguyen & Fablet 2024 (TrAISformer) | IEEE Access 12, 21596–21609 |
  | Tritsarolis et al. 2024 | authors, venue and year confirmed on arXiv; **pages and IEEE DOI not confirmed** (DBLP blocked automated access), so cited with arXiv:2405.19870 |

  - Two placeholder references (TODO authors) were replaced.
  - The Related-work claims were limited to what the sources state. Claims about FedNautilus's numerical results were left out, because those came from a summary, not the text.
- **Appendix tables A1–A4** (equal updates, vessel type, sensitivity, tuning grid): generated by `scripts/paper_tables.py` from the result files and `results/logs/tune3_log.txt`, run on the VM, written to `results/tables/`.
- **Files from the VM added to the repository:** `results/audit_8wk/` (cohort audit), and `results/logs/` (preprocessing log, CV diagnostic, tuning logs).
- **Manuscript (private):** cohort details from the audit added: 3,063 vessels with passages; median 12 training passages, IQR 4–46; top-10 vessels hold 9 % of training windows.
- **Seen:** no replication results. The replication's audit, tests and cohort were seen while monitoring: 792 vessels (112 sparse, 680 rich), all 56 days present, 21/21 tests passed.

## D-31 · 30 Nov · Figure revision and a new post-hoc figure (author's request: "some figures look bad, maybe linear and CTRV is not needed")
- **Figures 3 and 4 revised:**
  - CTRV and linear fit are removed from the figures. Their far-off values compressed every axis and hid the differences between the methods that matter.
  - They stay in Table 3 (marked †) and in §6.1, because reviewers will ask for a turn-aware baseline.
  - Fig. 3 shows 8 key methods with value labels and the number of test windows per motion category.
- **New Figure 7 (post-hoc, exploratory):** error relative to CV by amount of local training history.
  - Per-vessel test errors, averaged over seeds first, are taken from `runs_final` (fixed-round selection).
  - Vessels are binned by training passages: 1, 2–3, 4–10, 11–30, 31–100, >100.
  - The vessel-equal mean of (method − CV) is plotted per bin, with a 95 % vessel-bootstrap interval (2,000 resamples, seed 0).
  - Methods: Local, Pooled, FedAvg 25 %, FedAvg 100 % uniform, FedAvg 25 % + FT.
  - **Why:** it answers the paper's question (vessels with little history) directly, rather than through the 1–3-passage cut-off. It was decided after the results were seen, so it is labelled post-hoc and descriptive. The bins were fixed in this entry before the figure was computed.
- **Where it runs:** on the VM, through `scripts/figures.py --runs runs_final`.

## D-32 · 30 Nov · Replication R1 results recorded (before interpretation)
- **Run:** tag `prereg-r1` (commit 5b52518), clean clone `~/fl_rep` on the VM, low priority, 10:23–13:50 UTC.
  - All 56 days downloaded; 21/21 tests passed; 33/33 training jobs completed; no failures, no deviations.
- **Cohort:**
  - 68,434 passages; 2,882 vessels with passages.
  - 794 eligible in the audit, of which 792 kept windows after quality control: 112 sparse, 680 rich.
  - Windows: 2,427,031 training, 486,555 validation, 1,010,082 test.
  - Dataset hashes: windows.npz f4bd2ce8…, vessels.csv 8cdf5547….
- **Physics reference P** (validation, chosen by the script): CV 503.7 m < CTRV 618.4 m < linear fit 634.5 m, so P = CV.
- **Registered outcomes** (fixed rounds; 95 % vessel-bootstrap CI; Holm-adjusted one-sided p):

  | | Contrast | Vessels | Weighting | Estimate (m) | 95 % CI | Holm p | Outcome |
  |---|---|---|---|---|---|---|---|
  | H1 | FedAvg 25 % − CV | sparse (112) | vessel-equal | +5.4 | [−9.7, +23.1] | 0.731 | not supported |
  | H2 | FedAvg uniform − CV | sparse (112) | vessel-equal | −20.4 | [−32.1, −8.7] | 0.0012 | supported |
  | H3 | FedAvg uniform − FedAvg 100 % | all (792) | window-weighted | +38.7 | [+27.6, +50.0] | 0.0004 | supported |
  | H4 | FedAvg 25 % + FT − Local | all (792) | vessel-equal | −21.5 | [−28.2, −15.2] | 0.0004 | supported |

  - Holm and interval decisions agree for all four.
  - Equal-update selection gives the same four outcomes; H1 there is +4.1 [−10.6, +21.6].
- **Files:**
  - `results/replication/`: `prereg_r1.md`/`.json`, `fl_summary.md`, `posthoc.md`, audit, figures, provenance;
  - `runs/nyh_2023_rep/`: per-vessel results; logs excluded.

## D-33 · 30 Nov · Replication interpreted and integrated into the paper
- **Interpretation:** the registered outcomes (D-32) match the original pattern for all four hypotheses. Effect sizes are close:

  | Contrast (sparse vessels unless noted) | Original (m) | Replication (m) |
  |---|---|---|
  | FedAvg 25 % − Local | −41.3 | −41.8 |
  | Local − CV | +50.9 | +47.2 |
  | Pooled − CV | −6.0 (n.s.) | −2.8 (n.s.) |
  | FedAvg 25 % + FT − Local, all vessels | −21.6 | −21.5 |

  The paper's conclusions are therefore stated as replicated. The secondary findings H2–H4 are now confirmatory as well as the primary result (H1).
- **New outputs** (descriptive; drawn only from the existing result files):
  - Figure "original vs replication" (`fig_replication`): paired differences, sparse vs CV and all vs Local;
  - Table 4 (`tab_4_replication.tex`) from `prereg_r1.json` and `prereg_codecheck_original.json`.
- **Manuscript (private):**
  - the abstract states the replication;
  - §6.3 reports H1–H4 exactly as registered, with intervals and Holm decisions;
  - Discussion, limitations (now "two consecutive summer periods") and Conclusions updated.
  - Remaining TODOs are the author's own details only: affiliation, acknowledgements, confirmations, and the Zenodo DOI at submission.

## D-34 · 30 Nov · Submission package (author's instruction: "go ahead with submission package")
- **Scope**, from `paper/SUBMISSION_PLAN.md` §C. No change to data, code paths used by the results, hyper-parameters or registered analyses.
  1. **Fresh-clone reproduction:**
     - a new clone of the current commit on the VM, in a new folder, with a new NOAA download;
     - command: `./reproduce.sh` (config/nyh_2023.env, frozen tuning);
     - run at low priority (nice 19, idle I/O) beside the other project's simulation, which is not touched;
     - pass criterion, fixed in advance: windows and vessel hashes identical to the reference, and every 5-seed mean within TOL_M = 5 m of `results/fl_summary.md` (verdict REPRODUCED in the compare stage).
     - The outcome is reported whatever it is.
  2. **Manuscript:**
     - guide boxes off (`\guidefalse`);
     - word count against the journal guideline;
     - a British-spelling pass;
     - alt text for every figure;
     - high-resolution TIFF exports produced by the pipeline (`figures.py --formats pdf,png,tif`).
  3. **Supplementary material**, one PDF built from existing files only:
     - the pre-registration;
     - the protocol and its amendments;
     - the post-hoc analyses;
     - the decision log.
  4. **Cover letter and suggested reviewers:** drafted for the author's approval. Reviewers are authors of cited work, with no known link to the author; affiliations are checked on public pages.
- **Not done without the author:**
  - making the repository public;
  - the Zenodo DOI;
  - author details and statements;
  - the submission itself.

## D-35 · 1 Dec · Results re-check before submission (author's request: "check results for this project again")
- **What was checked:** every number in the manuscript against the result files:
  - `results/fl_summary.md`, `results/posthoc.md`, `results/figures/fig_history_values.csv`;
  - `results/prereg_codecheck_original.md`, `results/replication/{prereg_r1,fl_summary}.md`;
  - the audits and preprocessing logs.
- **Outcome:** all reported estimates, intervals, shares, vessel counts and window counts match. No number was wrong. Three wordings were imprecise and are corrected; none changes a conclusion.
  1. **History figure (§6.6).** The text said "uniform FedAvg was the only arm below CV in every group". Pooled training's means are also below CV in every group, with intervals including 0 for 1–10 passages. Corrected to "the only arm whose interval lay below CV in every group".
  2. **Table 4 against Table 3.** The registered script (`prereg_r1.py`) draws its own 10,000 bootstrap resamples, so its interval limits for the original study differ from those of `analyze.py` and `posthoc.py` by up to 0.6 m. Example for H1: [−10.5, +26.5] in Table 4 against [−10.8, +26.3] in Table 3. The estimates are identical. A note is added to the Table 4 caption, in `paper_tables.py`.
  3. **Replication cohort.** The audit counts 794 eligible vessels (114 sparse). Preprocessing dropped two sparse vessels that had no training or test window left after quality control, giving 792 (112 sparse). This is now stated in §6.3. It is not a deviation: it is the same rule as in the original study, where no vessel was dropped.

## D-36 · 1 Dec · Submission package assembled; fresh-clone check under way
- **Manuscript:**
  - guide boxes off;
  - British spelling checked (no changes needed);
  - about 4,800 words of text and a 149-word abstract; 17 pages, within the 20-page limit.
- **Layout fixes:** the Data heading is no longer orphaned; the appendix tables now come after the references.
- **Text fixes:**
  - the corrections of D-35;
  - the vessel-type sentence now names the four high-speed craft (+91.8 m), which lost more than the ferries.
- **Figures:**
  - regenerated on the VM from the committed result files;
  - Fig 3 value labels now sit on a white backing so the CV line does not cross them;
  - TIFF at 600 dpi, plus vector PDF, for all eight figures (Fig 2 from its TikZ source);
  - `fig_history_values.csv` is byte-identical to the earlier one;
  - alt text written for every figure, and each statement checked against the result files.
- **Supplementary material:** a 34-page PDF combining, unchanged, the pre-registration, the protocol, both registered-analysis outputs, the post-hoc analyses and this log.
- **Cover letter and suggested reviewers:** drafted for the author's approval. The four reviewers are authors of related work; affiliations were taken from their papers and public repositories (University of Piraeus, NATO STO CMRE, IMT Atlantique, UiT). E-mails were not guessed; the author takes them from institutional pages.
- **Fresh-clone check (D-34), status at 05:54 UTC:**
  - new clone of commit ab8bfd7;
  - all 56 NOAA days downloaded again;
  - `windows.npz` and `vessels.csv` identical to the original run;
  - 21/21 checks passed;
  - training under way.
  - The REPRODUCED verdict will be recorded when the compare stage ends.

## D-37 · 1 Dec · Fresh-clone reproduction: REPRODUCED (pass criterion of D-34 met)
- **Run:** a new clone of commit ab8bfd7 on the VM ran `./reproduce.sh` from scratch, at low priority, from 05:34 to 07:45 UTC (2 h 11 min), with 0 failed jobs. It covered every stage:
  - Python environment;
  - new download of all 56 NOAA days;
  - audit and preprocessing;
  - verification and tests;
  - 33 training jobs;
  - analysis, post-hoc, figures and comparison.
- **Data:** `windows.npz` and `vessels.csv` byte-identical to the original run; 21/21 checks passed.
- **Results:** all 312 numbers of `results/fl_summary.md` compared, none missing. Largest absolute difference **0.0 m** (tolerance 5 m). **Verdict: REPRODUCED within tolerance.**
- **Output:** `results/fresh_clone_comparison.md`.
- **Consequence:** no change to the paper. The claim that the full study is reproduced with one command is verified from a clean start.

## D-38 · 5 Dec · Public archive and Zenodo DOI
- **GitHub:** repository `bsciftler/fl-ais-vessel-forecasting` made public.
- **Release:** tag `v1.0.0` at commit 2c41dae.
- **Zenodo:** DOI **10.5281/zenodo.24865501** (version); concept DOI 10.5281/zenodo.24865500.
- **Manuscript:** Data availability statement updated; no remaining author TODOs in red.
