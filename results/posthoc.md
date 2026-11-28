# Post-hoc analyses (declared after the test results were seen; descriptive, not confirmatory)

Declared 28 Nov 2026 after `results/fl_summary.md` was read (DECISION_LOG.md, D-17). CIs: 95 %, vessel bootstrap, 10 000 resamples, no multiplicity adjustment. Negative differences = method better than reference. Per-vessel errors are averaged over seeds first.

## Fixed number of rounds

Seeds per configuration: CV 1, local 5, pooled 5, fedavg 0.25 5, fedavg 0.5 5, fedavg 1 5, fedavg 1 uniform 5, fedavg 0.25 +FT 5, fedavg 0.5 +FT 5, fedavg 1 +FT 5, fedavg 1 uniform +FT 5

### P1. Window-weighted error (each test forecast counts equally)

| method | vessel-equal all | window-weighted all | window-weighted sparse | window-weighted rich |
|---|---|---|---|---|
| CV | 463.0 | 563.8 | 246.8 | 576.1 |
| local | 429.2 | 410.7 | 272.4 | 416.1 |
| pooled | 413.9 | 389.5 | 241.9 | 395.3 |
| fedavg 0.25 | 433.2 | 454.9 | 250.9 | 462.9 |
| fedavg 0.5 | 433.8 | 448.7 | 252.2 | 456.3 |
| fedavg 1 | 435.6 | 447.9 | 255.3 | 455.4 |
| fedavg 1 uniform | 419.7 | 487.0 | 233.0 | 496.9 |
| fedavg 0.25 +FT | 407.6 | 397.8 | 246.3 | 403.7 |
| fedavg 0.5 +FT | 407.7 | 395.5 | 246.1 | 401.4 |
| fedavg 1 +FT | 408.2 | 396.0 | 246.8 | 401.8 |
| fedavg 1 uniform +FT | 401.7 | 425.9 | 233.5 | 433.4 |

Test-window share by vessel type (what the window-weighted metric is dominated by):

| type | vessels | test windows | share of windows |
|---|---|---|---|
| passenger/ferry | 178 | 455587 | 41.4% |
| towing | 138 | 320048 | 29.1% |
| other | 75 | 90442 | 8.2% |
| sailing/pleasure | 438 | 87410 | 7.9% |
| tug | 19 | 43500 | 4.0% |
| high-speed craft | 4 | 33976 | 3.1% |
| special craft | 35 | 30921 | 2.8% |
| cargo | 38 | 20739 | 1.9% |
| tanker | 16 | 10507 | 1.0% |
| fishing | 13 | 4936 | 0.4% |
| unknown | 11 | 2370 | 0.2% |
| dredge/dive/military | 4 | 658 | 0.1% |

Window-weighted paired difference vs local:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| CV | local | sparse | -25.6 | [-40.5, -13.5] | 192 | 50% |
| CV | local | rich | +160.1 | [+127.1, +195.7] | 777 | 5% |
| CV | local | all | +153.1 | [+120.9, +186.4] | 969 | 7% |
| pooled | local | sparse | -30.6 | [-44.8, -17.9] | 192 | 74% |
| pooled | local | rich | -20.8 | [-37.5, -4.2] | 777 | 54% |
| pooled | local | all | -21.2 | [-37.5, -5.2] | 969 | 55% |
| fedavg 0.25 | local | sparse | -21.5 | [-35.8, -7.5] | 192 | 61% |
| fedavg 0.25 | local | rich | +46.8 | [+29.2, +65.7] | 777 | 42% |
| fedavg 0.25 | local | all | +44.3 | [+27.0, +62.7] | 969 | 42% |
| fedavg 0.5 | local | sparse | -20.2 | [-34.9, -6.0] | 192 | 61% |
| fedavg 0.5 | local | rich | +40.3 | [+23.0, +58.9] | 777 | 49% |
| fedavg 0.5 | local | all | +38.0 | [+21.4, +55.6] | 969 | 49% |
| fedavg 1 | local | sparse | -17.2 | [-32.0, -2.0] | 192 | 57% |
| fedavg 1 | local | rich | +39.4 | [+21.9, +57.8] | 777 | 49% |
| fedavg 1 | local | all | +37.3 | [+20.8, +55.2] | 969 | 49% |
| fedavg 1 uniform | local | sparse | -39.4 | [-54.7, -27.1] | 192 | 86% |
| fedavg 1 uniform | local | rich | +80.8 | [+58.3, +106.2] | 777 | 31% |
| fedavg 1 uniform | local | all | +76.3 | [+54.1, +100.2] | 969 | 33% |
| fedavg 0.25 +FT | local | sparse | -26.2 | [-37.8, -17.3] | 192 | 83% |
| fedavg 0.25 +FT | local | rich | -12.3 | [-21.0, -3.7] | 777 | 75% |
| fedavg 0.25 +FT | local | all | -12.8 | [-21.2, -4.6] | 969 | 76% |
| fedavg 0.5 +FT | local | sparse | -26.3 | [-38.2, -16.9] | 192 | 84% |
| fedavg 0.5 +FT | local | rich | -14.7 | [-23.6, -5.4] | 777 | 76% |
| fedavg 0.5 +FT | local | all | -15.1 | [-23.9, -6.4] | 969 | 77% |
| fedavg 1 +FT | local | sparse | -25.6 | [-38.5, -15.7] | 192 | 84% |
| fedavg 1 +FT | local | rich | -14.2 | [-23.6, -4.9] | 777 | 76% |
| fedavg 1 +FT | local | all | -14.7 | [-23.3, -5.7] | 969 | 76% |
| fedavg 1 uniform +FT | local | sparse | -38.9 | [-53.4, -27.8] | 192 | 90% |
| fedavg 1 uniform +FT | local | rich | +17.3 | [+8.8, +25.9] | 777 | 62% |
| fedavg 1 uniform +FT | local | all | +15.2 | [+7.1, +23.7] | 969 | 63% |

Window-weighted paired difference vs CV:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| local | CV | sparse | +25.6 | [+13.6, +39.9] | 192 | 40% |
| local | CV | rich | -160.1 | [-195.6, -127.5] | 777 | 94% |
| local | CV | all | -153.1 | [-187.0, -121.5] | 969 | 92% |
| pooled | CV | sparse | -5.0 | [-9.3, +0.2] | 192 | 76% |
| pooled | CV | rich | -180.9 | [-216.4, -145.3] | 777 | 94% |
| pooled | CV | all | -174.3 | [-209.3, -140.2] | 969 | 93% |
| fedavg 0.25 | CV | sparse | +4.1 | [-1.5, +11.0] | 192 | 60% |
| fedavg 0.25 | CV | rich | -113.3 | [-135.0, -92.0] | 777 | 93% |
| fedavg 0.25 | CV | all | -108.9 | [-129.9, -88.2] | 969 | 92% |
| fedavg 0.5 | CV | sparse | +5.4 | [-0.7, +13.1] | 192 | 61% |
| fedavg 0.5 | CV | rich | -119.8 | [-143.6, -96.8] | 777 | 93% |
| fedavg 0.5 | CV | all | -115.1 | [-138.6, -92.6] | 969 | 92% |
| fedavg 1 | CV | sparse | +8.4 | [+1.7, +17.1] | 192 | 58% |
| fedavg 1 | CV | rich | -120.7 | [-145.3, -97.2] | 777 | 92% |
| fedavg 1 | CV | all | -115.9 | [-139.6, -92.5] | 969 | 91% |
| fedavg 1 uniform | CV | sparse | -13.8 | [-18.0, -10.3] | 192 | 82% |
| fedavg 1 uniform | CV | rich | -79.3 | [-92.2, -66.5] | 777 | 96% |
| fedavg 1 uniform | CV | all | -76.8 | [-89.4, -64.5] | 969 | 95% |
| fedavg 0.25 +FT | CV | sparse | -0.6 | [-8.7, +7.0] | 192 | 52% |
| fedavg 0.25 +FT | CV | rich | -172.4 | [-205.1, -141.5] | 777 | 97% |
| fedavg 0.25 +FT | CV | all | -165.9 | [-197.6, -135.6] | 969 | 96% |
| fedavg 0.5 +FT | CV | sparse | -0.7 | [-9.2, +7.1] | 192 | 56% |
| fedavg 0.5 +FT | CV | rich | -174.8 | [-207.7, -143.0] | 777 | 97% |
| fedavg 0.5 +FT | CV | all | -168.2 | [-200.2, -137.2] | 969 | 96% |
| fedavg 1 +FT | CV | sparse | -0.0 | [-8.8, +8.2] | 192 | 55% |
| fedavg 1 +FT | CV | rich | -174.3 | [-206.3, -142.8] | 777 | 97% |
| fedavg 1 +FT | CV | all | -167.8 | [-199.8, -136.6] | 969 | 96% |
| fedavg 1 uniform +FT | CV | sparse | -13.3 | [-22.4, -5.0] | 192 | 64% |
| fedavg 1 uniform +FT | CV | rich | -142.8 | [-171.9, -115.3] | 777 | 98% |
| fedavg 1 uniform +FT | CV | all | -137.9 | [-166.1, -111.8] | 969 | 97% |

### P2. Paired difference vs CV by group x sailing/pleasure (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| local | CV | sparse, sailing/pleasure | +71.0 | [+37.1, +109.3] | 130 | 24% |
| local | CV | sparse, other types | +8.8 | [-7.4, +26.9] | 62 | 52% |
| local | CV | rich, sailing/pleasure | +1.4 | [-11.0, +12.8] | 308 | 39% |
| local | CV | rich, other types | -91.5 | [-109.0, -75.5] | 469 | 90% |
| pooled | CV | sparse, sailing/pleasure | -3.2 | [-42.2, +23.3] | 130 | 47% |
| pooled | CV | sparse, other types | -11.8 | [-20.7, -3.4] | 62 | 74% |
| pooled | CV | rich, sailing/pleasure | -9.5 | [-19.8, -0.1] | 308 | 62% |
| pooled | CV | rich, other types | -92.6 | [-110.1, -76.4] | 469 | 88% |
| fedavg 0.25 | CV | sparse, sailing/pleasure | +19.1 | [-10.9, +43.0] | 130 | 39% |
| fedavg 0.25 | CV | sparse, other types | -10.3 | [-22.8, +0.6] | 62 | 56% |
| fedavg 0.25 | CV | rich, sailing/pleasure | -2.9 | [-12.9, +7.0] | 308 | 60% |
| fedavg 0.25 | CV | rich, other types | -63.5 | [-74.9, -52.1] | 469 | 85% |
| fedavg 0.5 | CV | sparse, sailing/pleasure | +21.1 | [-16.0, +49.1] | 130 | 42% |
| fedavg 0.5 | CV | sparse, other types | -9.3 | [-22.7, +2.3] | 62 | 56% |
| fedavg 0.5 | CV | rich, sailing/pleasure | +1.4 | [-9.3, +11.9] | 308 | 58% |
| fedavg 0.5 | CV | rich, other types | -65.9 | [-78.2, -54.1] | 469 | 85% |
| fedavg 1 | CV | sparse, sailing/pleasure | +26.5 | [-10.3, +55.6] | 130 | 40% |
| fedavg 1 | CV | sparse, other types | -5.9 | [-18.4, +5.8] | 62 | 52% |
| fedavg 1 | CV | rich, sailing/pleasure | +3.2 | [-7.9, +14.1] | 308 | 58% |
| fedavg 1 | CV | rich, other types | -65.3 | [-77.3, -53.7] | 469 | 83% |
| fedavg 1 uniform | CV | sparse, sailing/pleasure | -25.9 | [-51.5, -7.2] | 130 | 59% |
| fedavg 1 uniform | CV | sparse, other types | -21.8 | [-30.1, -14.2] | 62 | 81% |
| fedavg 1 uniform | CV | rich, sailing/pleasure | -32.7 | [-41.2, -24.9] | 308 | 79% |
| fedavg 1 uniform | CV | rich, other types | -57.9 | [-66.7, -49.3] | 469 | 94% |
| fedavg 0.25 +FT | CV | sparse, sailing/pleasure | +19.2 | [-10.5, +44.1] | 130 | 33% |
| fedavg 0.25 +FT | CV | sparse, other types | -21.2 | [-37.4, -6.3] | 62 | 69% |
| fedavg 0.25 +FT | CV | rich, sailing/pleasure | -19.2 | [-29.6, -9.4] | 308 | 60% |
| fedavg 0.25 +FT | CV | rich, other types | -104.3 | [-120.2, -89.0] | 469 | 95% |
| fedavg 0.5 +FT | CV | sparse, sailing/pleasure | +16.5 | [-18.6, +44.1] | 130 | 34% |
| fedavg 0.5 +FT | CV | sparse, other types | -20.1 | [-36.0, -4.7] | 62 | 73% |
| fedavg 0.5 +FT | CV | rich, sailing/pleasure | -17.1 | [-27.0, -7.1] | 308 | 60% |
| fedavg 0.5 +FT | CV | rich, other types | -104.8 | [-121.3, -89.7] | 469 | 95% |
| fedavg 1 +FT | CV | sparse, sailing/pleasure | +17.9 | [-18.9, +45.4] | 130 | 33% |
| fedavg 1 +FT | CV | sparse, other types | -19.8 | [-35.8, -4.2] | 62 | 73% |
| fedavg 1 +FT | CV | rich, sailing/pleasure | -16.9 | [-27.7, -6.7] | 308 | 59% |
| fedavg 1 +FT | CV | rich, other types | -104.4 | [-119.8, -89.9] | 469 | 95% |
| fedavg 1 uniform +FT | CV | sparse, sailing/pleasure | -17.3 | [-44.8, +3.7] | 130 | 48% |
| fedavg 1 uniform +FT | CV | sparse, other types | -28.2 | [-40.8, -17.2] | 62 | 77% |
| fedavg 1 uniform +FT | CV | rich, sailing/pleasure | -34.7 | [-45.1, -24.7] | 308 | 77% |
| fedavg 1 uniform +FT | CV | rich, other types | -95.3 | [-108.9, -82.7] | 469 | 97% |

### P2. Paired difference vs local by group x sailing/pleasure (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| CV | local | sparse, sailing/pleasure | -71.0 | [-108.5, -36.0] | 130 | 62% |
| CV | local | sparse, other types | -8.8 | [-26.6, +7.8] | 62 | 35% |
| CV | local | rich, sailing/pleasure | -1.4 | [-12.9, +10.5] | 308 | 52% |
| CV | local | rich, other types | +91.5 | [+75.1, +108.6] | 469 | 9% |
| pooled | local | sparse, sailing/pleasure | -74.3 | [-120.4, -32.8] | 130 | 63% |
| pooled | local | sparse, other types | -20.6 | [-39.1, -4.2] | 62 | 61% |
| pooled | local | rich, sailing/pleasure | -10.9 | [-23.7, +1.5] | 308 | 66% |
| pooled | local | rich, other types | -1.1 | [-11.9, +9.5] | 469 | 51% |
| fedavg 0.25 | local | sparse, sailing/pleasure | -51.9 | [-92.3, -13.7] | 130 | 58% |
| fedavg 0.25 | local | sparse, other types | -19.1 | [-38.9, -1.2] | 62 | 48% |
| fedavg 0.25 | local | rich, sailing/pleasure | -4.3 | [-16.8, +8.6] | 308 | 67% |
| fedavg 0.25 | local | rich, other types | +28.0 | [+17.3, +38.9] | 469 | 43% |
| fedavg 0.5 | local | sparse, sailing/pleasure | -49.9 | [-93.5, -10.2] | 130 | 58% |
| fedavg 0.5 | local | sparse, other types | -18.0 | [-37.3, -1.1] | 62 | 50% |
| fedavg 0.5 | local | rich, sailing/pleasure | +0.0 | [-13.2, +13.3] | 308 | 64% |
| fedavg 0.5 | local | rich, other types | +25.6 | [+15.2, +36.3] | 469 | 47% |
| fedavg 1 | local | sparse, sailing/pleasure | -44.5 | [-88.4, -3.9] | 130 | 55% |
| fedavg 1 | local | sparse, other types | -14.6 | [-33.8, +2.0] | 62 | 44% |
| fedavg 1 | local | rich, sailing/pleasure | +1.9 | [-11.4, +15.2] | 308 | 64% |
| fedavg 1 | local | rich, other types | +26.2 | [+15.9, +36.7] | 469 | 46% |
| fedavg 1 uniform | local | sparse, sailing/pleasure | -96.9 | [-136.5, -60.3] | 130 | 75% |
| fedavg 1 uniform | local | sparse, other types | -30.5 | [-51.1, -13.2] | 62 | 77% |
| fedavg 1 uniform | local | rich, sailing/pleasure | -34.1 | [-44.8, -23.3] | 308 | 79% |
| fedavg 1 uniform | local | rich, other types | +33.6 | [+22.1, +45.4] | 469 | 44% |
| fedavg 0.25 +FT | local | sparse, sailing/pleasure | -51.8 | [-86.7, -19.7] | 130 | 58% |
| fedavg 0.25 +FT | local | sparse, other types | -30.0 | [-46.7, -15.8] | 62 | 79% |
| fedavg 0.25 +FT | local | rich, sailing/pleasure | -20.5 | [-29.7, -12.0] | 308 | 73% |
| fedavg 0.25 +FT | local | rich, other types | -12.8 | [-18.9, -6.7] | 469 | 76% |
| fedavg 0.5 +FT | local | sparse, sailing/pleasure | -54.5 | [-92.8, -20.6] | 130 | 59% |
| fedavg 0.5 +FT | local | sparse, other types | -28.8 | [-45.0, -15.0] | 62 | 81% |
| fedavg 0.5 +FT | local | rich, sailing/pleasure | -18.5 | [-27.7, -9.3] | 308 | 72% |
| fedavg 0.5 +FT | local | rich, other types | -13.4 | [-19.6, -6.9] | 469 | 77% |
| fedavg 1 +FT | local | sparse, sailing/pleasure | -53.1 | [-92.0, -18.1] | 130 | 58% |
| fedavg 1 +FT | local | sparse, other types | -28.5 | [-45.2, -14.3] | 62 | 82% |
| fedavg 1 +FT | local | rich, sailing/pleasure | -18.3 | [-27.8, -9.2] | 308 | 71% |
| fedavg 1 +FT | local | rich, other types | -12.9 | [-18.9, -6.8] | 469 | 75% |
| fedavg 1 uniform +FT | local | sparse, sailing/pleasure | -88.4 | [-125.6, -55.4] | 130 | 72% |
| fedavg 1 uniform +FT | local | sparse, other types | -37.0 | [-53.5, -22.6] | 62 | 84% |
| fedavg 1 uniform +FT | local | rich, sailing/pleasure | -36.1 | [-45.7, -26.9] | 308 | 87% |
| fedavg 1 uniform +FT | local | rich, other types | -3.8 | [-10.4, +2.5] | 469 | 76% |

### P3. Vessels with vs without validation windows

| group | vessels | with val windows | without |
|---|---|---|---|
| sparse | 192 | 62 | 130 |
| rich | 777 | 541 | 236 |
| all | 969 | 603 | 366 |

Paired difference vs CV (vessel-equal):

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| local | CV | sparse, with val windows | +7.8 | [-2.9, +19.3] | 62 | 26% |
| local | CV | sparse, no val windows | +71.5 | [+36.5, +110.4] | 130 | 36% |
| local | CV | rich, with val windows | -82.1 | [-97.1, -68.2] | 541 | 79% |
| local | CV | rich, no val windows | +8.3 | [-7.1, +23.8] | 236 | 50% |
| pooled | CV | sparse, with val windows | -3.3 | [-22.8, +16.4] | 62 | 58% |
| pooled | CV | sparse, no val windows | -7.3 | [-45.9, +17.3] | 130 | 55% |
| pooled | CV | rich, with val windows | -77.2 | [-91.9, -63.6] | 541 | 81% |
| pooled | CV | rich, no val windows | -19.5 | [-35.7, -3.3] | 236 | 69% |
| fedavg 0.25 | CV | sparse, with val windows | +7.1 | [-19.7, +31.7] | 62 | 53% |
| fedavg 0.25 | CV | sparse, no val windows | +10.8 | [-16.5, +32.1] | 130 | 41% |
| fedavg 0.25 | CV | rich, with val windows | -52.6 | [-62.5, -43.1] | 541 | 79% |
| fedavg 0.25 | CV | rich, no val windows | -9.5 | [-23.1, +5.4] | 236 | 67% |
| fedavg 1 | CV | sparse, with val windows | +14.8 | [-12.2, +41.6] | 62 | 52% |
| fedavg 1 | CV | sparse, no val windows | +16.7 | [-19.3, +43.4] | 130 | 40% |
| fedavg 1 | CV | rich, with val windows | -51.5 | [-62.3, -40.9] | 541 | 77% |
| fedavg 1 | CV | rich, no val windows | -7.5 | [-21.0, +6.8] | 236 | 63% |
| fedavg 1 uniform | CV | sparse, with val windows | -25.6 | [-44.6, -8.3] | 62 | 68% |
| fedavg 1 uniform | CV | sparse, no val windows | -24.0 | [-48.5, -7.5] | 130 | 65% |
| fedavg 1 uniform | CV | rich, with val windows | -55.9 | [-63.3, -48.9] | 541 | 90% |
| fedavg 1 uniform | CV | rich, no val windows | -29.6 | [-40.9, -17.7] | 236 | 82% |
| fedavg 0.25 +FT | CV | sparse, with val windows | -6.8 | [-26.8, +13.1] | 62 | 56% |
| fedavg 0.25 +FT | CV | sparse, no val windows | +12.3 | [-17.7, +36.4] | 130 | 39% |
| fedavg 0.25 +FT | CV | rich, with val windows | -92.8 | [-106.2, -79.9] | 541 | 89% |
| fedavg 0.25 +FT | CV | rich, no val windows | -19.5 | [-35.1, -3.4] | 236 | 63% |
| fedavg 1 uniform +FT | CV | sparse, with val windows | -29.5 | [-49.3, -12.7] | 62 | 71% |
| fedavg 1 uniform +FT | CV | sparse, no val windows | -16.8 | [-43.2, +2.5] | 130 | 51% |
| fedavg 1 uniform +FT | CV | rich, with val windows | -89.1 | [-100.5, -78.3] | 541 | 96% |
| fedavg 1 uniform +FT | CV | rich, no val windows | -30.6 | [-44.5, -16.4] | 236 | 73% |

Paired difference vs local (vessel-equal):

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| pooled | local | sparse, with val windows | -11.1 | [-32.3, +10.3] | 62 | 58% |
| pooled | local | sparse, no val windows | -78.8 | [-124.2, -38.6] | 130 | 65% |
| pooled | local | rich, with val windows | +4.9 | [-3.8, +13.8] | 541 | 50% |
| pooled | local | rich, no val windows | -27.8 | [-44.4, -11.4] | 236 | 73% |
| fedavg 0.25 | local | sparse, with val windows | -0.7 | [-25.7, +23.7] | 62 | 53% |
| fedavg 0.25 | local | sparse, no val windows | -60.7 | [-100.8, -24.0] | 130 | 56% |
| fedavg 0.25 | local | rich, with val windows | +29.6 | [+20.3, +39.3] | 541 | 46% |
| fedavg 0.25 | local | rich, no val windows | -17.8 | [-33.3, -1.9] | 236 | 67% |
| fedavg 1 | local | sparse, with val windows | +7.0 | [-19.2, +33.4] | 62 | 52% |
| fedavg 1 | local | sparse, no val windows | -54.8 | [-98.5, -15.7] | 130 | 51% |
| fedavg 1 | local | rich, with val windows | +30.6 | [+21.0, +40.7] | 541 | 48% |
| fedavg 1 | local | rich, no val windows | -15.8 | [-31.2, -0.1] | 236 | 65% |
| fedavg 1 uniform | local | sparse, with val windows | -33.4 | [-53.0, -16.1] | 62 | 66% |
| fedavg 1 uniform | local | sparse, no val windows | -95.5 | [-135.2, -59.2] | 130 | 80% |
| fedavg 1 uniform | local | rich, with val windows | +26.3 | [+16.4, +36.8] | 541 | 49% |
| fedavg 1 uniform | local | rich, no val windows | -37.9 | [-52.3, -24.3] | 236 | 79% |
| fedavg 0.25 +FT | local | sparse, with val windows | -14.5 | [-35.3, +5.8] | 62 | 61% |
| fedavg 0.25 +FT | local | sparse, no val windows | -59.2 | [-93.4, -28.5] | 130 | 67% |
| fedavg 0.25 +FT | local | rich, with val windows | -10.7 | [-16.0, -5.4] | 541 | 74% |
| fedavg 0.25 +FT | local | rich, no val windows | -27.8 | [-39.2, -16.9] | 236 | 78% |
| fedavg 1 uniform +FT | local | sparse, with val windows | -37.2 | [-56.9, -19.9] | 62 | 73% |
| fedavg 1 uniform +FT | local | sparse, no val windows | -88.3 | [-124.7, -55.3] | 130 | 77% |
| fedavg 1 uniform +FT | local | rich, with val windows | -6.9 | [-12.6, -1.3] | 541 | 77% |
| fedavg 1 uniform +FT | local | rich, no val windows | -38.9 | [-51.8, -26.7] | 236 | 87% |

### P4. Direct contrasts for statements in the discussion (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| fedavg 1 uniform | fedavg 1 | sparse | -40.6 | [-52.4, -28.9] | 192 | 88% |
| fedavg 1 uniform | fedavg 1 | rich | -9.8 | [-14.3, -5.4] | 777 | 68% |
| fedavg 1 uniform | fedavg 1 | all | -15.9 | [-20.2, -11.6] | 969 | 72% |
| fedavg 1 uniform | pooled | sparse | -18.5 | [-28.0, -6.7] | 192 | 71% |
| fedavg 1 uniform | pooled | rich | +11.8 | [+5.1, +19.0] | 777 | 58% |
| fedavg 1 uniform | pooled | all | +5.8 | [-0.1, +11.9] | 969 | 61% |
| fedavg 1 uniform +FT | fedavg 1 +FT | sparse | -26.6 | [-35.9, -16.9] | 192 | 86% |
| fedavg 1 uniform +FT | fedavg 1 +FT | rich | -1.6 | [-4.6, +1.4] | 777 | 58% |
| fedavg 1 uniform +FT | fedavg 1 +FT | all | -6.6 | [-9.7, -3.4] | 969 | 63% |
| fedavg 0.25 +FT | pooled | sparse | +12.2 | [+0.9, +24.6] | 192 | 44% |
| fedavg 0.25 +FT | pooled | rich | -10.9 | [-15.6, -6.2] | 777 | 68% |
| fedavg 0.25 +FT | pooled | all | -6.3 | [-10.7, -1.8] | 969 | 63% |
| fedavg 1 uniform +FT | pooled | sparse | -14.8 | [-26.1, -2.2] | 192 | 61% |
| fedavg 1 uniform +FT | pooled | rich | -11.6 | [-17.4, -5.8] | 777 | 75% |
| fedavg 1 uniform +FT | pooled | all | -12.3 | [-17.5, -6.9] | 969 | 72% |
| fedavg 0.25 +FT | fedavg 0.25 | sparse | -3.5 | [-12.3, +5.6] | 192 | 52% |
| fedavg 0.25 +FT | fedavg 0.25 | rich | -31.0 | [-36.1, -26.2] | 777 | 77% |
| fedavg 0.25 +FT | fedavg 0.25 | all | -25.6 | [-30.1, -21.2] | 969 | 72% |
| fedavg 0.25 | fedavg 1 | sparse | -6.5 | [-11.1, -0.0] | 192 | 73% |
| fedavg 0.25 | fedavg 1 | rich | -1.4 | [-2.6, -0.0] | 777 | 48% |
| fedavg 0.25 | fedavg 1 | all | -2.4 | [-3.8, -0.7] | 969 | 53% |

Same contrasts, window-weighted:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| fedavg 1 uniform | fedavg 1 | sparse | -22.2 | [-30.7, -15.7] | 192 | 91% |
| fedavg 1 uniform | fedavg 1 | rich | +41.5 | [+28.7, +54.0] | 777 | 30% |
| fedavg 1 uniform | fedavg 1 | all | +39.1 | [+27.1, +51.0] | 969 | 32% |
| fedavg 1 uniform | pooled | sparse | -8.8 | [-13.1, -5.5] | 192 | 60% |
| fedavg 1 uniform | pooled | rich | +101.6 | [+77.3, +126.3] | 777 | 24% |
| fedavg 1 uniform | pooled | all | +97.5 | [+74.1, +121.3] | 969 | 26% |
| fedavg 1 uniform +FT | fedavg 1 +FT | sparse | -13.3 | [-17.5, -10.2] | 192 | 89% |
| fedavg 1 uniform +FT | fedavg 1 +FT | rich | +31.6 | [+23.0, +40.3] | 777 | 22% |
| fedavg 1 uniform +FT | fedavg 1 +FT | all | +29.9 | [+21.6, +38.2] | 969 | 24% |
| fedavg 0.25 +FT | pooled | sparse | +4.4 | [-3.2, +11.2] | 192 | 42% |
| fedavg 0.25 +FT | pooled | rich | +8.5 | [-1.5, +18.7] | 777 | 71% |
| fedavg 0.25 +FT | pooled | all | +8.3 | [-1.4, +17.9] | 969 | 70% |
| fedavg 1 uniform +FT | pooled | sparse | -8.3 | [-17.5, +0.2] | 192 | 58% |
| fedavg 1 uniform +FT | pooled | rich | +38.1 | [+21.6, +54.9] | 777 | 66% |
| fedavg 1 uniform +FT | pooled | all | +36.4 | [+20.2, +53.0] | 969 | 66% |
| fedavg 0.25 +FT | fedavg 0.25 | sparse | -4.6 | [-14.1, +3.6] | 192 | 56% |
| fedavg 0.25 +FT | fedavg 0.25 | rich | -59.1 | [-73.1, -46.5] | 777 | 95% |
| fedavg 0.25 +FT | fedavg 0.25 | all | -57.1 | [-70.6, -44.7] | 969 | 94% |
| fedavg 0.25 | fedavg 1 | sparse | -4.4 | [-6.1, -3.0] | 192 | 83% |
| fedavg 0.25 | fedavg 1 | rich | +7.5 | [+4.9, +10.0] | 777 | 25% |
| fedavg 0.25 | fedavg 1 | all | +7.0 | [+4.6, +9.5] | 969 | 27% |

## Equal cumulative client updates

Seeds per configuration: CV 1, local 5, pooled 5, fedavg 0.25 5, fedavg 0.5 5, fedavg 1 5, fedavg 1 uniform 5, fedavg 0.25 +FT 5, fedavg 0.5 +FT 5, fedavg 1 +FT 5, fedavg 1 uniform +FT 5

### P1. Window-weighted error (each test forecast counts equally)

| method | vessel-equal all | window-weighted all | window-weighted sparse | window-weighted rich |
|---|---|---|---|---|
| CV | 463.0 | 563.8 | 246.8 | 576.1 |
| local | 429.2 | 410.7 | 272.4 | 416.1 |
| pooled | 413.9 | 389.5 | 241.9 | 395.3 |
| fedavg 0.25 | 432.0 | 446.7 | 250.3 | 454.4 |
| fedavg 0.5 | 432.5 | 444.3 | 251.3 | 451.8 |
| fedavg 1 | 435.6 | 447.9 | 255.3 | 455.4 |
| fedavg 1 uniform | 419.7 | 487.0 | 233.0 | 496.9 |
| fedavg 0.25 +FT | 408.2 | 398.0 | 246.3 | 403.9 |
| fedavg 0.5 +FT | 408.2 | 395.9 | 245.7 | 401.7 |
| fedavg 1 +FT | 408.2 | 396.0 | 246.8 | 401.8 |
| fedavg 1 uniform +FT | 401.7 | 425.9 | 233.5 | 433.4 |

Test-window share by vessel type (what the window-weighted metric is dominated by):

| type | vessels | test windows | share of windows |
|---|---|---|---|
| passenger/ferry | 178 | 455587 | 41.4% |
| towing | 138 | 320048 | 29.1% |
| other | 75 | 90442 | 8.2% |
| sailing/pleasure | 438 | 87410 | 7.9% |
| tug | 19 | 43500 | 4.0% |
| high-speed craft | 4 | 33976 | 3.1% |
| special craft | 35 | 30921 | 2.8% |
| cargo | 38 | 20739 | 1.9% |
| tanker | 16 | 10507 | 1.0% |
| fishing | 13 | 4936 | 0.4% |
| unknown | 11 | 2370 | 0.2% |
| dredge/dive/military | 4 | 658 | 0.1% |

Window-weighted paired difference vs local:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| CV | local | sparse | -25.6 | [-40.4, -13.3] | 192 | 50% |
| CV | local | rich | +160.1 | [+127.6, +194.4] | 777 | 5% |
| CV | local | all | +153.1 | [+121.4, +187.0] | 969 | 7% |
| pooled | local | sparse | -30.6 | [-44.8, -17.9] | 192 | 74% |
| pooled | local | rich | -20.8 | [-37.6, -3.9] | 777 | 54% |
| pooled | local | all | -21.2 | [-37.9, -4.9] | 969 | 55% |
| fedavg 0.25 | local | sparse | -22.1 | [-36.7, -7.8] | 192 | 68% |
| fedavg 0.25 | local | rich | +38.3 | [+21.3, +56.4] | 777 | 54% |
| fedavg 0.25 | local | all | +36.0 | [+19.8, +53.1] | 969 | 54% |
| fedavg 0.5 | local | sparse | -21.1 | [-35.9, -6.6] | 192 | 64% |
| fedavg 0.5 | local | rich | +35.8 | [+19.3, +53.6] | 777 | 52% |
| fedavg 0.5 | local | all | +33.6 | [+17.5, +51.1] | 969 | 53% |
| fedavg 1 | local | sparse | -17.2 | [-32.7, -2.0] | 192 | 57% |
| fedavg 1 | local | rich | +39.4 | [+21.8, +57.8] | 777 | 49% |
| fedavg 1 | local | all | +37.3 | [+20.5, +55.3] | 969 | 49% |
| fedavg 1 uniform | local | sparse | -39.4 | [-54.7, -27.5] | 192 | 86% |
| fedavg 1 uniform | local | rich | +80.8 | [+58.3, +105.3] | 777 | 31% |
| fedavg 1 uniform | local | all | +76.3 | [+54.3, +100.2] | 969 | 33% |
| fedavg 0.25 +FT | local | sparse | -26.2 | [-38.8, -16.6] | 192 | 83% |
| fedavg 0.25 +FT | local | rich | -12.1 | [-21.6, -2.6] | 777 | 77% |
| fedavg 0.25 +FT | local | all | -12.7 | [-21.7, -3.5] | 969 | 77% |
| fedavg 0.5 +FT | local | sparse | -26.8 | [-39.3, -17.1] | 192 | 83% |
| fedavg 0.5 +FT | local | rich | -14.3 | [-23.8, -4.8] | 777 | 76% |
| fedavg 0.5 +FT | local | all | -14.8 | [-23.7, -5.7] | 969 | 76% |
| fedavg 1 +FT | local | sparse | -25.6 | [-38.6, -15.8] | 192 | 84% |
| fedavg 1 +FT | local | rich | -14.2 | [-23.4, -4.9] | 777 | 76% |
| fedavg 1 +FT | local | all | -14.7 | [-23.5, -5.7] | 969 | 76% |
| fedavg 1 uniform +FT | local | sparse | -38.9 | [-53.3, -27.6] | 192 | 90% |
| fedavg 1 uniform +FT | local | rich | +17.3 | [+8.8, +26.2] | 777 | 62% |
| fedavg 1 uniform +FT | local | all | +15.2 | [+6.9, +23.9] | 969 | 63% |

Window-weighted paired difference vs CV:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| local | CV | sparse | +25.6 | [+13.4, +40.2] | 192 | 40% |
| local | CV | rich | -160.1 | [-194.9, -127.9] | 777 | 94% |
| local | CV | all | -153.1 | [-186.9, -121.1] | 969 | 92% |
| pooled | CV | sparse | -5.0 | [-9.4, -0.1] | 192 | 76% |
| pooled | CV | rich | -180.9 | [-217.2, -145.3] | 777 | 94% |
| pooled | CV | all | -174.3 | [-209.4, -139.7] | 969 | 93% |
| fedavg 0.25 | CV | sparse | +3.5 | [-2.8, +11.6] | 192 | 65% |
| fedavg 0.25 | CV | rich | -121.8 | [-145.9, -98.4] | 777 | 94% |
| fedavg 0.25 | CV | all | -117.1 | [-140.1, -94.3] | 969 | 93% |
| fedavg 0.5 | CV | sparse | +4.5 | [-1.6, +12.2] | 192 | 62% |
| fedavg 0.5 | CV | rich | -124.3 | [-148.6, -100.4] | 777 | 94% |
| fedavg 0.5 | CV | all | -119.5 | [-143.7, -95.5] | 969 | 93% |
| fedavg 1 | CV | sparse | +8.4 | [+1.7, +17.0] | 192 | 58% |
| fedavg 1 | CV | rich | -120.7 | [-144.8, -96.8] | 777 | 92% |
| fedavg 1 | CV | all | -115.9 | [-139.7, -92.5] | 969 | 91% |
| fedavg 1 uniform | CV | sparse | -13.8 | [-18.0, -10.2] | 192 | 82% |
| fedavg 1 uniform | CV | rich | -79.3 | [-92.7, -66.9] | 777 | 96% |
| fedavg 1 uniform | CV | all | -76.8 | [-89.5, -64.5] | 969 | 95% |
| fedavg 0.25 +FT | CV | sparse | -0.6 | [-9.3, +7.5] | 192 | 56% |
| fedavg 0.25 +FT | CV | rich | -172.2 | [-204.6, -141.0] | 777 | 97% |
| fedavg 0.25 +FT | CV | all | -165.8 | [-196.7, -134.9] | 969 | 96% |
| fedavg 0.5 +FT | CV | sparse | -1.2 | [-9.6, +6.7] | 192 | 56% |
| fedavg 0.5 +FT | CV | rich | -174.4 | [-206.7, -143.1] | 777 | 97% |
| fedavg 0.5 +FT | CV | all | -167.9 | [-200.1, -137.7] | 969 | 96% |
| fedavg 1 +FT | CV | sparse | -0.0 | [-8.8, +8.4] | 192 | 55% |
| fedavg 1 +FT | CV | rich | -174.3 | [-206.5, -142.7] | 777 | 97% |
| fedavg 1 +FT | CV | all | -167.8 | [-199.8, -137.3] | 969 | 96% |
| fedavg 1 uniform +FT | CV | sparse | -13.3 | [-22.2, -5.2] | 192 | 64% |
| fedavg 1 uniform +FT | CV | rich | -142.8 | [-172.4, -116.2] | 777 | 98% |
| fedavg 1 uniform +FT | CV | all | -137.9 | [-166.0, -112.3] | 969 | 97% |

### P2. Paired difference vs CV by group x sailing/pleasure (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| local | CV | sparse, sailing/pleasure | +71.0 | [+37.0, +109.1] | 130 | 24% |
| local | CV | sparse, other types | +8.8 | [-7.7, +26.9] | 62 | 52% |
| local | CV | rich, sailing/pleasure | +1.4 | [-10.9, +12.8] | 308 | 39% |
| local | CV | rich, other types | -91.5 | [-108.6, -75.3] | 469 | 90% |
| pooled | CV | sparse, sailing/pleasure | -3.2 | [-43.6, +23.2] | 130 | 47% |
| pooled | CV | sparse, other types | -11.8 | [-20.8, -3.0] | 62 | 74% |
| pooled | CV | rich, sailing/pleasure | -9.5 | [-20.0, +0.2] | 308 | 62% |
| pooled | CV | rich, other types | -92.6 | [-109.6, -76.1] | 469 | 88% |
| fedavg 0.25 | CV | sparse, sailing/pleasure | +22.3 | [-14.2, +51.6] | 130 | 41% |
| fedavg 0.25 | CV | sparse, other types | -10.8 | [-22.5, -0.1] | 62 | 60% |
| fedavg 0.25 | CV | rich, sailing/pleasure | -0.8 | [-11.6, +10.1] | 308 | 62% |
| fedavg 0.25 | CV | rich, other types | -68.3 | [-80.3, -56.2] | 469 | 87% |
| fedavg 0.5 | CV | sparse, sailing/pleasure | +18.9 | [-20.5, +48.6] | 130 | 40% |
| fedavg 0.5 | CV | sparse, other types | -11.4 | [-24.7, +0.7] | 62 | 56% |
| fedavg 0.5 | CV | rich, sailing/pleasure | +2.0 | [-9.1, +12.6] | 308 | 59% |
| fedavg 0.5 | CV | rich, other types | -68.0 | [-80.9, -55.5] | 469 | 86% |
| fedavg 1 | CV | sparse, sailing/pleasure | +26.5 | [-10.4, +55.1] | 130 | 40% |
| fedavg 1 | CV | sparse, other types | -5.9 | [-18.8, +5.9] | 62 | 52% |
| fedavg 1 | CV | rich, sailing/pleasure | +3.2 | [-7.4, +14.3] | 308 | 58% |
| fedavg 1 | CV | rich, other types | -65.3 | [-77.3, -53.5] | 469 | 83% |
| fedavg 1 uniform | CV | sparse, sailing/pleasure | -25.9 | [-51.4, -7.2] | 130 | 59% |
| fedavg 1 uniform | CV | sparse, other types | -21.8 | [-30.2, -14.2] | 62 | 81% |
| fedavg 1 uniform | CV | rich, sailing/pleasure | -32.7 | [-41.0, -24.8] | 308 | 79% |
| fedavg 1 uniform | CV | rich, other types | -57.9 | [-66.4, -49.1] | 469 | 94% |
| fedavg 0.25 +FT | CV | sparse, sailing/pleasure | +16.9 | [-17.5, +43.2] | 130 | 34% |
| fedavg 0.25 +FT | CV | sparse, other types | -22.3 | [-37.2, -8.3] | 62 | 73% |
| fedavg 0.25 +FT | CV | rich, sailing/pleasure | -16.8 | [-27.5, -6.9] | 308 | 59% |
| fedavg 0.25 +FT | CV | rich, other types | -103.8 | [-119.2, -88.8] | 469 | 95% |
| fedavg 0.5 +FT | CV | sparse, sailing/pleasure | +14.3 | [-23.6, +42.1] | 130 | 34% |
| fedavg 0.5 +FT | CV | sparse, other types | -21.4 | [-37.7, -5.2] | 62 | 74% |
| fedavg 0.5 +FT | CV | rich, sailing/pleasure | -14.9 | [-25.1, -5.0] | 308 | 60% |
| fedavg 0.5 +FT | CV | rich, other types | -104.5 | [-120.5, -89.5] | 469 | 95% |
| fedavg 1 +FT | CV | sparse, sailing/pleasure | +17.9 | [-18.6, +45.5] | 130 | 33% |
| fedavg 1 +FT | CV | sparse, other types | -19.8 | [-35.7, -4.0] | 62 | 73% |
| fedavg 1 +FT | CV | rich, sailing/pleasure | -16.9 | [-27.2, -7.0] | 308 | 59% |
| fedavg 1 +FT | CV | rich, other types | -104.4 | [-119.5, -89.5] | 469 | 95% |
| fedavg 1 uniform +FT | CV | sparse, sailing/pleasure | -17.3 | [-44.5, +3.2] | 130 | 48% |
| fedavg 1 uniform +FT | CV | sparse, other types | -28.2 | [-41.1, -17.3] | 62 | 77% |
| fedavg 1 uniform +FT | CV | rich, sailing/pleasure | -34.7 | [-45.1, -24.8] | 308 | 77% |
| fedavg 1 uniform +FT | CV | rich, other types | -95.3 | [-108.9, -82.8] | 469 | 97% |

### P2. Paired difference vs local by group x sailing/pleasure (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| CV | local | sparse, sailing/pleasure | -71.0 | [-108.9, -36.1] | 130 | 62% |
| CV | local | sparse, other types | -8.8 | [-26.5, +7.6] | 62 | 35% |
| CV | local | rich, sailing/pleasure | -1.4 | [-12.9, +10.6] | 308 | 52% |
| CV | local | rich, other types | +91.5 | [+75.2, +108.5] | 469 | 9% |
| pooled | local | sparse, sailing/pleasure | -74.3 | [-119.8, -32.3] | 130 | 63% |
| pooled | local | sparse, other types | -20.6 | [-39.1, -4.4] | 62 | 61% |
| pooled | local | rich, sailing/pleasure | -10.9 | [-23.6, +1.8] | 308 | 66% |
| pooled | local | rich, other types | -1.1 | [-11.8, +9.4] | 469 | 51% |
| fedavg 0.25 | local | sparse, sailing/pleasure | -48.8 | [-93.0, -8.4] | 130 | 58% |
| fedavg 0.25 | local | sparse, other types | -19.5 | [-37.7, -2.8] | 62 | 53% |
| fedavg 0.25 | local | rich, sailing/pleasure | -2.2 | [-15.1, +10.9] | 308 | 66% |
| fedavg 0.25 | local | rich, other types | +23.2 | [+12.7, +33.9] | 469 | 52% |
| fedavg 0.5 | local | sparse, sailing/pleasure | -52.1 | [-97.7, -12.1] | 130 | 57% |
| fedavg 0.5 | local | sparse, other types | -20.1 | [-38.8, -3.3] | 62 | 52% |
| fedavg 0.5 | local | rich, sailing/pleasure | +0.7 | [-12.7, +14.6] | 308 | 65% |
| fedavg 0.5 | local | rich, other types | +23.5 | [+12.8, +34.5] | 469 | 49% |
| fedavg 1 | local | sparse, sailing/pleasure | -44.5 | [-88.7, -3.4] | 130 | 55% |
| fedavg 1 | local | sparse, other types | -14.6 | [-33.9, +2.0] | 62 | 44% |
| fedavg 1 | local | rich, sailing/pleasure | +1.9 | [-11.6, +15.3] | 308 | 64% |
| fedavg 1 | local | rich, other types | +26.2 | [+15.4, +37.0] | 469 | 46% |
| fedavg 1 uniform | local | sparse, sailing/pleasure | -96.9 | [-136.8, -61.2] | 130 | 75% |
| fedavg 1 uniform | local | sparse, other types | -30.5 | [-50.4, -12.9] | 62 | 77% |
| fedavg 1 uniform | local | rich, sailing/pleasure | -34.1 | [-45.0, -23.5] | 308 | 79% |
| fedavg 1 uniform | local | rich, other types | +33.6 | [+22.1, +45.6] | 469 | 44% |
| fedavg 0.25 +FT | local | sparse, sailing/pleasure | -54.1 | [-91.9, -20.5] | 130 | 57% |
| fedavg 0.25 +FT | local | sparse, other types | -31.0 | [-46.6, -17.3] | 62 | 82% |
| fedavg 0.25 +FT | local | rich, sailing/pleasure | -18.2 | [-27.8, -8.9] | 308 | 74% |
| fedavg 0.25 +FT | local | rich, other types | -12.3 | [-19.0, -5.7] | 469 | 76% |
| fedavg 0.5 +FT | local | sparse, sailing/pleasure | -56.8 | [-96.2, -23.1] | 130 | 58% |
| fedavg 0.5 +FT | local | sparse, other types | -30.2 | [-46.5, -15.9] | 62 | 81% |
| fedavg 0.5 +FT | local | rich, sailing/pleasure | -16.2 | [-25.7, -7.2] | 308 | 71% |
| fedavg 0.5 +FT | local | rich, other types | -13.0 | [-19.6, -6.4] | 469 | 76% |
| fedavg 1 +FT | local | sparse, sailing/pleasure | -53.1 | [-91.9, -18.8] | 130 | 58% |
| fedavg 1 +FT | local | sparse, other types | -28.5 | [-45.0, -13.9] | 62 | 82% |
| fedavg 1 +FT | local | rich, sailing/pleasure | -18.3 | [-27.8, -9.1] | 308 | 71% |
| fedavg 1 +FT | local | rich, other types | -12.9 | [-19.1, -6.8] | 469 | 75% |
| fedavg 1 uniform +FT | local | sparse, sailing/pleasure | -88.4 | [-125.1, -55.1] | 130 | 72% |
| fedavg 1 uniform +FT | local | sparse, other types | -37.0 | [-53.7, -22.9] | 62 | 84% |
| fedavg 1 uniform +FT | local | rich, sailing/pleasure | -36.1 | [-45.7, -26.8] | 308 | 87% |
| fedavg 1 uniform +FT | local | rich, other types | -3.8 | [-10.4, +2.8] | 469 | 76% |

### P3. Vessels with vs without validation windows

| group | vessels | with val windows | without |
|---|---|---|---|
| sparse | 192 | 62 | 130 |
| rich | 777 | 541 | 236 |
| all | 969 | 603 | 366 |

Paired difference vs CV (vessel-equal):

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| local | CV | sparse, with val windows | +7.8 | [-2.7, +19.1] | 62 | 26% |
| local | CV | sparse, no val windows | +71.5 | [+36.4, +109.2] | 130 | 36% |
| local | CV | rich, with val windows | -82.1 | [-97.0, -68.0] | 541 | 79% |
| local | CV | rich, no val windows | +8.3 | [-6.3, +23.6] | 236 | 50% |
| pooled | CV | sparse, with val windows | -3.3 | [-23.0, +16.7] | 62 | 58% |
| pooled | CV | sparse, no val windows | -7.3 | [-45.5, +17.0] | 130 | 55% |
| pooled | CV | rich, with val windows | -77.2 | [-91.8, -63.3] | 541 | 81% |
| pooled | CV | rich, no val windows | -19.5 | [-35.8, -2.7] | 236 | 69% |
| fedavg 0.25 | CV | sparse, with val windows | +11.7 | [-18.2, +40.2] | 62 | 55% |
| fedavg 0.25 | CV | sparse, no val windows | +11.5 | [-22.9, +37.1] | 130 | 43% |
| fedavg 0.25 | CV | rich, with val windows | -55.6 | [-66.1, -45.4] | 541 | 81% |
| fedavg 0.25 | CV | rich, no val windows | -9.3 | [-23.2, +6.2] | 236 | 67% |
| fedavg 1 | CV | sparse, with val windows | +14.8 | [-11.6, +40.4] | 62 | 52% |
| fedavg 1 | CV | sparse, no val windows | +16.7 | [-18.7, +44.2] | 130 | 40% |
| fedavg 1 | CV | rich, with val windows | -51.5 | [-62.1, -41.2] | 541 | 77% |
| fedavg 1 | CV | rich, no val windows | -7.5 | [-21.0, +6.7] | 236 | 63% |
| fedavg 1 uniform | CV | sparse, with val windows | -25.6 | [-44.9, -8.3] | 62 | 68% |
| fedavg 1 uniform | CV | sparse, no val windows | -24.0 | [-48.2, -7.5] | 130 | 65% |
| fedavg 1 uniform | CV | rich, with val windows | -55.9 | [-63.4, -48.9] | 541 | 90% |
| fedavg 1 uniform | CV | rich, no val windows | -29.6 | [-41.0, -17.5] | 236 | 82% |
| fedavg 0.25 +FT | CV | sparse, with val windows | -0.5 | [-22.7, +22.0] | 62 | 58% |
| fedavg 0.25 +FT | CV | sparse, no val windows | +6.5 | [-27.5, +32.1] | 130 | 41% |
| fedavg 0.25 +FT | CV | rich, with val windows | -90.7 | [-104.2, -78.0] | 541 | 88% |
| fedavg 0.25 +FT | CV | rich, no val windows | -20.2 | [-35.0, -5.3] | 236 | 65% |
| fedavg 1 uniform +FT | CV | sparse, with val windows | -29.5 | [-48.4, -12.1] | 62 | 71% |
| fedavg 1 uniform +FT | CV | sparse, no val windows | -16.8 | [-42.7, +2.8] | 130 | 51% |
| fedavg 1 uniform +FT | CV | rich, with val windows | -89.1 | [-100.8, -78.1] | 541 | 96% |
| fedavg 1 uniform +FT | CV | rich, no val windows | -30.6 | [-44.8, -16.4] | 236 | 73% |

Paired difference vs local (vessel-equal):

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| pooled | local | sparse, with val windows | -11.1 | [-31.6, +10.0] | 62 | 58% |
| pooled | local | sparse, no val windows | -78.8 | [-124.7, -39.0] | 130 | 65% |
| pooled | local | rich, with val windows | +4.9 | [-4.0, +13.9] | 541 | 50% |
| pooled | local | rich, no val windows | -27.8 | [-44.3, -11.2] | 236 | 73% |
| fedavg 0.25 | local | sparse, with val windows | +3.9 | [-23.9, +31.2] | 62 | 55% |
| fedavg 0.25 | local | sparse, no val windows | -60.0 | [-103.0, -21.8] | 130 | 58% |
| fedavg 0.25 | local | rich, with val windows | +26.6 | [+17.3, +36.2] | 541 | 53% |
| fedavg 0.25 | local | rich, no val windows | -17.6 | [-33.6, -1.9] | 236 | 69% |
| fedavg 1 | local | sparse, with val windows | +7.0 | [-18.1, +33.1] | 62 | 52% |
| fedavg 1 | local | sparse, no val windows | -54.8 | [-98.0, -16.3] | 130 | 51% |
| fedavg 1 | local | rich, with val windows | +30.6 | [+21.5, +40.5] | 541 | 48% |
| fedavg 1 | local | rich, no val windows | -15.8 | [-31.9, -0.2] | 236 | 65% |
| fedavg 1 uniform | local | sparse, with val windows | -33.4 | [-52.3, -15.6] | 62 | 66% |
| fedavg 1 uniform | local | sparse, no val windows | -95.5 | [-134.7, -60.0] | 130 | 80% |
| fedavg 1 uniform | local | rich, with val windows | +26.3 | [+16.5, +36.8] | 541 | 49% |
| fedavg 1 uniform | local | rich, no val windows | -37.9 | [-52.4, -24.6] | 236 | 79% |
| fedavg 0.25 +FT | local | sparse, with val windows | -8.3 | [-29.6, +14.0] | 62 | 60% |
| fedavg 0.25 +FT | local | sparse, no val windows | -65.0 | [-102.2, -32.5] | 130 | 68% |
| fedavg 0.25 +FT | local | rich, with val windows | -8.6 | [-14.4, -2.8] | 541 | 72% |
| fedavg 0.25 +FT | local | rich, no val windows | -28.5 | [-41.0, -17.1] | 236 | 81% |
| fedavg 1 uniform +FT | local | sparse, with val windows | -37.2 | [-57.0, -19.7] | 62 | 73% |
| fedavg 1 uniform +FT | local | sparse, no val windows | -88.3 | [-125.1, -54.9] | 130 | 77% |
| fedavg 1 uniform +FT | local | rich, with val windows | -6.9 | [-12.6, -1.1] | 541 | 77% |
| fedavg 1 uniform +FT | local | rich, no val windows | -38.9 | [-51.8, -26.4] | 236 | 87% |

### P4. Direct contrasts for statements in the discussion (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| fedavg 1 uniform | fedavg 1 | sparse | -40.6 | [-52.4, -28.6] | 192 | 88% |
| fedavg 1 uniform | fedavg 1 | rich | -9.8 | [-14.2, -5.3] | 777 | 68% |
| fedavg 1 uniform | fedavg 1 | all | -15.9 | [-20.3, -11.6] | 969 | 72% |
| fedavg 1 uniform | pooled | sparse | -18.5 | [-28.1, -6.9] | 192 | 71% |
| fedavg 1 uniform | pooled | rich | +11.8 | [+4.9, +18.8] | 777 | 58% |
| fedavg 1 uniform | pooled | all | +5.8 | [-0.2, +12.1] | 969 | 61% |
| fedavg 1 uniform +FT | fedavg 1 +FT | sparse | -26.6 | [-36.1, -17.2] | 192 | 86% |
| fedavg 1 uniform +FT | fedavg 1 +FT | rich | -1.6 | [-4.7, +1.4] | 777 | 58% |
| fedavg 1 uniform +FT | fedavg 1 +FT | all | -6.6 | [-9.7, -3.4] | 969 | 63% |
| fedavg 0.25 +FT | pooled | sparse | +10.3 | [+1.0, +20.2] | 192 | 47% |
| fedavg 0.25 +FT | pooled | rich | -9.6 | [-13.9, -5.4] | 777 | 70% |
| fedavg 0.25 +FT | pooled | all | -5.7 | [-9.7, -1.8] | 969 | 66% |
| fedavg 1 uniform +FT | pooled | sparse | -14.8 | [-26.1, -2.4] | 192 | 61% |
| fedavg 1 uniform +FT | pooled | rich | -11.6 | [-17.5, -5.8] | 777 | 75% |
| fedavg 1 uniform +FT | pooled | all | -12.3 | [-17.5, -6.8] | 969 | 72% |
| fedavg 0.25 +FT | fedavg 0.25 | sparse | -7.3 | [-15.7, +0.9] | 192 | 51% |
| fedavg 0.25 +FT | fedavg 0.25 | rich | -27.8 | [-32.1, -23.4] | 777 | 76% |
| fedavg 0.25 +FT | fedavg 0.25 | all | -23.7 | [-27.7, -19.8] | 969 | 71% |
| fedavg 0.25 | fedavg 1 | sparse | -4.5 | [-7.4, -1.6] | 192 | 74% |
| fedavg 0.25 | fedavg 1 | rich | -3.4 | [-4.4, -2.4] | 777 | 76% |
| fedavg 0.25 | fedavg 1 | all | -3.6 | [-4.6, -2.6] | 969 | 76% |

Same contrasts, window-weighted:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| fedavg 1 uniform | fedavg 1 | sparse | -22.2 | [-30.6, -15.7] | 192 | 91% |
| fedavg 1 uniform | fedavg 1 | rich | +41.5 | [+29.1, +53.9] | 777 | 30% |
| fedavg 1 uniform | fedavg 1 | all | +39.1 | [+26.7, +51.3] | 969 | 32% |
| fedavg 1 uniform | pooled | sparse | -8.8 | [-13.1, -5.5] | 192 | 60% |
| fedavg 1 uniform | pooled | rich | +101.6 | [+76.8, +125.7] | 777 | 24% |
| fedavg 1 uniform | pooled | all | +97.5 | [+73.5, +121.1] | 969 | 26% |
| fedavg 1 uniform +FT | fedavg 1 +FT | sparse | -13.3 | [-17.5, -10.2] | 192 | 89% |
| fedavg 1 uniform +FT | fedavg 1 +FT | rich | +31.6 | [+23.1, +40.4] | 777 | 22% |
| fedavg 1 uniform +FT | fedavg 1 +FT | all | +29.9 | [+21.6, +38.2] | 969 | 24% |
| fedavg 0.25 +FT | pooled | sparse | +4.4 | [-3.5, +11.9] | 192 | 51% |
| fedavg 0.25 +FT | pooled | rich | +8.7 | [-0.9, +18.4] | 777 | 72% |
| fedavg 0.25 +FT | pooled | all | +8.5 | [-1.0, +17.9] | 969 | 71% |
| fedavg 1 uniform +FT | pooled | sparse | -8.3 | [-17.7, +0.3] | 192 | 58% |
| fedavg 1 uniform +FT | pooled | rich | +38.1 | [+21.6, +55.1] | 777 | 66% |
| fedavg 1 uniform +FT | pooled | all | +36.4 | [+20.2, +53.0] | 969 | 66% |
| fedavg 0.25 +FT | fedavg 0.25 | sparse | -4.1 | [-14.1, +5.2] | 192 | 57% |
| fedavg 0.25 +FT | fedavg 0.25 | rich | -50.4 | [-61.6, -39.8] | 777 | 94% |
| fedavg 0.25 +FT | fedavg 0.25 | all | -48.7 | [-60.0, -38.6] | 969 | 92% |
| fedavg 0.25 | fedavg 1 | sparse | -4.9 | [-6.1, -4.0] | 192 | 92% |
| fedavg 0.25 | fedavg 1 | rich | -1.1 | [-2.4, +0.3] | 777 | 69% |
| fedavg 0.25 | fedavg 1 | all | -1.2 | [-2.5, +0.1] | 969 | 70% |

