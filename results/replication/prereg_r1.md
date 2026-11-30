# Pre-registered analysis of replication R1

Runs: `runs/nyh_2023_rep`. Bootstrap: 10,000 vessel resamples, seed 0. Decision: 95 % CI on the predicted side of 0. Holm adjustment over H1-H4, family-wise alpha = 0.025 (one-sided).

## Primary: fixed-round selection

Physics reference chosen on validation (vessel-equal validation error, metres): CV 503.7, CTRV 618.4, linear fit 634.5 -> **P = CV**

Vessels: 792 (sparse 112, rich 680). Seeds per arm: CTRV 1, CV 1, fedavg 0.25 5, fedavg 0.25 +FT 5, fedavg 0.5 5, fedavg 0.5 +FT 5, fedavg 1 5, fedavg 1 +FT 5, fedavg 1 uniform 5, fedavg 1 uniform +FT 5, linear fit 1, local 5, pooled 5

| | contrast | group | weighting | predicted | estimate [m] | 95 % CI | one-sided p | Holm p | outcome |
|---|---|---|---|---|---|---|---|---|---|
| H1 | fedavg 0.25 - CV | sparse (112) | vessel-equal | < 0 | +5.4 | [-9.7, +23.1] | 0.7314 | 0.7314 | not supported |
| H2 | fedavg 1 uniform - CV | sparse (112) | vessel-equal | < 0 | -20.4 | [-32.1, -8.7] | 0.0006 | 0.0012 | **supported** |
| H3 | fedavg 1 uniform - fedavg 1 | all (792) | window-weighted | > 0 | +38.7 | [+27.6, +50.0] | 0.0001 | 0.0004 | **supported** |
| H4 | fedavg 0.25 +FT - local | all (792) | vessel-equal | < 0 | -21.5 | [-28.2, -15.2] | 0.0001 | 0.0004 | **supported** |

## Secondary: equal cumulative client updates

Physics reference chosen on validation (vessel-equal validation error, metres): CV 503.7, CTRV 618.4, linear fit 634.5 -> **P = CV**

Vessels: 792 (sparse 112, rich 680). Seeds per arm: CTRV 1, CV 1, fedavg 0.25 5, fedavg 0.25 +FT 5, fedavg 0.5 5, fedavg 0.5 +FT 5, fedavg 1 5, fedavg 1 +FT 5, fedavg 1 uniform 5, fedavg 1 uniform +FT 5, linear fit 1, local 5, pooled 5

| | contrast | group | weighting | predicted | estimate [m] | 95 % CI | one-sided p | Holm p | outcome |
|---|---|---|---|---|---|---|---|---|---|
| H1 | fedavg 0.25 - CV | sparse (112) | vessel-equal | < 0 | +4.1 | [-10.6, +21.6] | 0.6817 | 0.6817 | not supported |
| H2 | fedavg 1 uniform - CV | sparse (112) | vessel-equal | < 0 | -20.4 | [-32.1, -8.7] | 0.0006 | 0.0012 | **supported** |
| H3 | fedavg 1 uniform - fedavg 1 | all (792) | window-weighted | > 0 | +38.7 | [+27.6, +50.0] | 0.0001 | 0.0004 | **supported** |
| H4 | fedavg 0.25 +FT - local | all (792) | vessel-equal | < 0 | -21.5 | [-28.3, -15.2] | 0.0001 | 0.0004 | **supported** |

