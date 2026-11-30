# Pre-registration R1: replication on eight untouched weeks (New York Harbor, 7 Aug – 1 Oct 2023)

**Status:** frozen with git tag `prereg-r1`. The tag's commit and its GitHub push time are the registration timestamp.
**Written:** 30 Nov 2026, before any AIS data for 7 Aug – 1 Oct 2023 had been downloaded.
**Frozen by:** Claude, on the author's explicit instruction of 30 Nov 2026 ("utilize this VM yourself and make sure this paper is ready for writing with all results"). The author did not review this text separately before the freeze; this is recorded in DECISION_LOG D-29.
**Main study:** EXPERIMENT_PROTOCOL.md and DECISION_LOG.md (D-01 to D-28).

## 1. Purpose
The original study (5 Jun – 30 Jul 2023) gave the following:
- **The primary finding:** federated averaging with sample-count weights beat Local for sparse vessels but did not beat constant velocity (CV).
- **Two secondary findings**, which were hypothesis-generating:
  - uniform client weighting beat CV for sparse vessels, at a cost in per-forecast accuracy for high-traffic vessels;
  - FedAvg with per-vessel fine-tuning beat Local across the fleet.

Several of these were identified after the original test results were seen (D-07, D-17, D-19). This replication tests them on data that nobody has seen, with no changes to code, definitions or hyper-parameters.

## 2. What has been seen before freezing
- **Replication period:** no data of 7 Aug – 1 Oct 2023 has been downloaded or inspected by anyone working on this study. Checked on 30 Nov 2026: the VM holds only 5 Jun – 30 Jul 2023 (56 files); the author's computer holds only a few June files.
- **Original study:** all results of the original study are known (results/fl_summary.md, results/posthoc.md, results/with_baselines/fl_summary.md).
- **Code check:** the analysis script `scripts/prereg_r1.py` was run once on the **original** runs (`results/prereg_codecheck_original.md`). That output is shown in §8 as the pattern the original data imply.

## 3. Frozen elements (identical to the original study)
| Element | Specification |
|---|---|
| Code | Repository state at tag `prereg-r1`. The pipeline is `./reproduce.sh config/nyh_2023_rep.env` |
| Data | NOAA MarineCadastre AIS 2023, same box (lat 40.35–41.00, lon −74.35 to −73.55) |
| Period | 7 Aug – 1 Oct 2023 (56 days): train ≤ 10 Sep, validation 11–17 Sep, test 18 Sep – 1 Oct. Whole passages; boundary-crossing passages dropped |
| Definitions | Passages, windows, quality control, sparse = 1–3 training passages, motion categories: unchanged |
| Model and training | Unchanged (D-08) |
| Hyper-parameters | Frozen in `config/tuned_nyh_2023.json` (D-14). **No tuning on the replication data** |
| Arms | CV, CTRV, linear fit, Local, Pooled, FedAvg 25/50/100 % (+FT), FedAvg 100 % uniform (+FT) |
| Seeds | 1–5 |

## 4. Physics reference
Whichever of CV, CTRV and linear fit has the lowest vessel-equal **validation** error (vessels with validation windows) is the physics reference **P**. It is chosen by the script before any test number is computed for the hypotheses. The definitions of CTRV and linear fit are in D-25.

## 5. Hypotheses
All four use per-vessel test error at +5 min, averaged over each vessel's test windows and then over seeds 1–5, with fixed-round selection. Differences are paired by vessel.

| | Contrast | Vessels | Weighting | Predicted |
|---|---|---|---|---|
| **H1** | FedAvg 25 % (sample-count weights) − P | sparse | vessel-equal | < 0 |
| **H2** | FedAvg 100 % uniform weights − P | sparse | vessel-equal | < 0 |
| **H3** | FedAvg 100 % uniform − FedAvg 100 % (sample-count) | all | window-weighted (each forecast counts equally) | > 0 |
| **H4** | FedAvg 25 % + fine-tuning − Local | all | vessel-equal | < 0 |

- **What each hypothesis tests:**
  - H1 is the operational question: does standard federated learning beat physics for vessels with little history? The original study did **not** support it. If H1 is again not supported, the primary finding replicates.
  - H2, H3 and H4 test the secondary findings: the benefit of equal weighting, its cost, and the value of personalisation.

## 6. Analysis and decision rules
- **Statistics:** 95 % percentile intervals from 10,000 bootstrap resamples of vessels (seed 0). A hypothesis is **supported** if its interval lies entirely on the predicted side of 0.
- **Multiplicity:**
  - also reported: the one-sided bootstrap p-value, computed as (resamples on the wrong side of 0, inclusive, + 1) / (B + 1);
  - Holm adjustment over H1–H4 at family-wise α = 0.025. Any disagreement with the interval decision is flagged.
- **Secondary, descriptive:**
  - the same four contrasts with equal-cumulative-update selection;
  - all pre-specified tables of `analyze.py` and the post-hoc tables of `posthoc.py`;
  - the agreement in sign between the replication and the original for every paired contrast.
- **Reporting:** every hypothesis is reported whatever the outcome, in the paper's Results section and in Table 4. Anything not listed here is labelled exploratory.
- **The original decision rule still applies:** a FedAvg gain over Local that does not also beat P limits the operational case for FL.

## 7. Deviations policy
- **Allowed without breaking the registration:**
  - If NOAA files are missing for some days, the study proceeds with the available days and reports which are missing.
  - If the cohort differs from the original (for example fewer sparse vessels), all hypotheses are still tested and reported, with the vessel counts.
- **A deviation:** any change of code, definitions or hyper-parameters after replication data has been downloaded. It must be logged in DECISION_LOG.md with its reason, and the affected results reported both ways.
- **Software failure:** if a run fails for technical reasons (out of memory, a crash), the identical job is re-run. That is not a deviation.

## 8. Expected pattern (code check on the original study, not the replication)
From `results/prereg_codecheck_original.md`. The physics reference P was CV (validation 502.0 m, against 620.5 m for CTRV and 645.4 m for linear fit).

| | Estimate [m] | 95 % CI | Outcome on the original data |
|---|---|---|---|
| H1 | +9.6 | [−10.5, +26.5] | not supported |
| H2 | −24.5 | [−41.6, −11.5] | supported |
| H3 | +39.1 | [+27.0, +51.4] | supported |
| H4 | −21.6 | [−27.7, −15.6] | supported |
