# Pre-registered analysis of replication R1

**Code check on the ORIGINAL study (5 Jun-30 Jul 2023), run before the pre-registration was frozen. Not the replication.**

Runs: `runs_final`. Bootstrap: 10,000 vessel resamples, seed 0. Decision: 95 % CI on the predicted side of 0. Holm adjustment over H1-H4, family-wise alpha = 0.025 (one-sided).

## Primary: fixed-round selection

Physics reference chosen on validation (vessel-equal validation error, metres): CV 502.0, CTRV 620.5, linear fit 645.4 -> **P = CV**

Vessels: 969 (sparse 192, rich 777). Seeds per arm: CTRV 1, CV 1, fedavg 0.25 5, fedavg 0.25 +FT 5, fedavg 0.5 5, fedavg 0.5 +FT 5, fedavg 1 5, fedavg 1 +FT 5, fedavg 1 uniform 5, fedavg 1 uniform +FT 5, linear fit 1, local 5, pooled 5

| | contrast | group | weighting | predicted | estimate [m] | 95 % CI | one-sided p | Holm p | outcome |
|---|---|---|---|---|---|---|---|---|---|
| H1 | fedavg 0.25 - CV | sparse (192) | vessel-equal | < 0 | +9.6 | [-10.5, +26.5] | 0.8492 | 0.8492 | not supported |
| H2 | fedavg 1 uniform - CV | sparse (192) | vessel-equal | < 0 | -24.5 | [-41.6, -11.5] | 0.0001 | 0.0004 | **supported** |
| H3 | fedavg 1 uniform - fedavg 1 | all (969) | window-weighted | > 0 | +39.1 | [+27.0, +51.4] | 0.0001 | 0.0004 | **supported** |
| H4 | fedavg 0.25 +FT - local | all (969) | vessel-equal | < 0 | -21.6 | [-27.7, -15.6] | 0.0001 | 0.0004 | **supported** |

## Secondary: equal cumulative client updates

Physics reference chosen on validation (vessel-equal validation error, metres): CV 502.0, CTRV 620.5, linear fit 645.4 -> **P = CV**

Vessels: 969 (sparse 192, rich 777). Seeds per arm: CTRV 1, CV 1, fedavg 0.25 5, fedavg 0.25 +FT 5, fedavg 0.5 5, fedavg 0.5 +FT 5, fedavg 1 5, fedavg 1 +FT 5, fedavg 1 uniform 5, fedavg 1 uniform +FT 5, linear fit 1, local 5, pooled 5

| | contrast | group | weighting | predicted | estimate [m] | 95 % CI | one-sided p | Holm p | outcome |
|---|---|---|---|---|---|---|---|---|---|
| H1 | fedavg 0.25 - CV | sparse (192) | vessel-equal | < 0 | +11.6 | [-13.2, +31.7] | 0.8488 | 0.8488 | not supported |
| H2 | fedavg 1 uniform - CV | sparse (192) | vessel-equal | < 0 | -24.5 | [-41.6, -11.5] | 0.0001 | 0.0004 | **supported** |
| H3 | fedavg 1 uniform - fedavg 1 | all (969) | window-weighted | > 0 | +39.1 | [+27.0, +51.4] | 0.0001 | 0.0004 | **supported** |
| H4 | fedavg 0.25 +FT - local | all (969) | vessel-equal | < 0 | -21.0 | [-27.6, -14.6] | 0.0001 | 0.0004 | **supported** |

