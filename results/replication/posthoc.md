# Post-hoc analyses (declared after the test results were seen; descriptive, not confirmatory)

Declared 28 Nov 2026 after `results/fl_summary.md` was read (DECISION_LOG.md, D-17). CIs: 95 %, vessel bootstrap, 10 000 resamples, no multiplicity adjustment. Negative differences = method better than reference. Per-vessel errors are averaged over seeds first.

## Fixed number of rounds

Seeds per configuration: CV 1, CTRV 1, linear fit 1, local 5, pooled 5, fedavg 0.25 5, fedavg 0.5 5, fedavg 1 5, fedavg 1 uniform 5, fedavg 0.25 +FT 5, fedavg 0.5 +FT 5, fedavg 1 +FT 5, fedavg 1 uniform +FT 5

### P1. Window-weighted error (each test forecast counts equally)

| method | vessel-equal all | window-weighted all | window-weighted sparse | window-weighted rich |
|---|---|---|---|---|
| CV | 450.2 | 563.2 | 254.0 | 570.5 |
| CTRV | 556.9 | 676.6 | 325.1 | 684.9 |
| linear fit | 573.1 | 697.9 | 336.7 | 706.5 |
| local | 409.0 | 413.1 | 273.3 | 416.4 |
| pooled | 393.3 | 383.3 | 244.3 | 386.7 |
| fedavg 0.25 | 412.4 | 446.1 | 252.0 | 450.7 |
| fedavg 0.5 | 411.7 | 443.5 | 251.9 | 448.1 |
| fedavg 1 | 413.2 | 441.6 | 254.8 | 446.1 |
| fedavg 1 uniform | 405.6 | 480.4 | 234.2 | 486.2 |
| fedavg 0.25 +FT | 387.5 | 394.5 | 241.1 | 398.2 |
| fedavg 0.5 +FT | 387.6 | 393.3 | 242.4 | 396.9 |
| fedavg 1 +FT | 388.2 | 392.6 | 242.3 | 396.2 |
| fedavg 1 uniform +FT | 386.4 | 422.9 | 232.5 | 427.4 |

Test-window share by vessel type (what the window-weighted metric is dominated by):

| type | vessels | test windows | share of windows |
|---|---|---|---|
| passenger/ferry | 162 | 401111 | 39.7% |
| towing | 138 | 336054 | 33.3% |
| other | 65 | 93416 | 9.2% |
| tug | 18 | 43071 | 4.3% |
| special craft | 36 | 38355 | 3.8% |
| sailing/pleasure | 289 | 37043 | 3.7% |
| cargo | 42 | 30419 | 3.0% |
| high-speed craft | 4 | 12720 | 1.3% |
| tanker | 15 | 8155 | 0.8% |
| dredge/dive/military | 8 | 7638 | 0.8% |
| unknown | 11 | 1573 | 0.2% |
| fishing | 4 | 527 | 0.1% |

Window-weighted paired difference vs local:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| CV | local | sparse | -19.3 | [-37.4, -4.4] | 112 | 40% |
| CV | local | rich | +154.2 | [+120.0, +191.0] | 680 | 5% |
| CV | local | all | +150.1 | [+115.7, +187.4] | 792 | 6% |
| CTRV | local | sparse | +51.8 | [+33.5, +70.1] | 112 | 10% |
| CTRV | local | rich | +268.6 | [+229.0, +311.1] | 680 | 0% |
| CTRV | local | all | +263.5 | [+223.8, +304.2] | 792 | 0% |
| linear fit | local | sparse | +63.4 | [+44.8, +81.8] | 112 | 7% |
| linear fit | local | rich | +290.2 | [+246.6, +335.7] | 680 | 0% |
| linear fit | local | all | +284.9 | [+241.5, +330.0] | 792 | 0% |
| pooled | local | sparse | -29.0 | [-46.3, -14.7] | 112 | 79% |
| pooled | local | rich | -29.7 | [-51.6, -9.1] | 680 | 57% |
| pooled | local | all | -29.7 | [-51.2, -9.3] | 792 | 57% |
| fedavg 0.25 | local | sparse | -21.3 | [-39.5, -5.5] | 112 | 61% |
| fedavg 0.25 | local | rich | +34.3 | [+13.4, +55.8] | 680 | 53% |
| fedavg 0.25 | local | all | +33.0 | [+13.0, +53.6] | 792 | 53% |
| fedavg 0.5 | local | sparse | -21.4 | [-39.4, -5.9] | 112 | 52% |
| fedavg 0.5 | local | rich | +31.7 | [+10.7, +53.2] | 680 | 58% |
| fedavg 0.5 | local | all | +30.5 | [+10.2, +51.5] | 792 | 58% |
| fedavg 1 | local | sparse | -18.5 | [-37.1, -2.6] | 112 | 51% |
| fedavg 1 | local | rich | +29.7 | [+9.3, +51.0] | 680 | 57% |
| fedavg 1 | local | all | +28.6 | [+8.6, +49.0] | 792 | 57% |
| fedavg 1 uniform | local | sparse | -39.1 | [-57.4, -24.5] | 112 | 87% |
| fedavg 1 uniform | local | rich | +69.8 | [+45.9, +96.3] | 680 | 44% |
| fedavg 1 uniform | local | all | +67.3 | [+43.9, +92.7] | 792 | 45% |
| fedavg 0.25 +FT | local | sparse | -32.2 | [-47.1, -19.3] | 112 | 84% |
| fedavg 0.25 +FT | local | rich | -18.2 | [-31.1, -6.1] | 680 | 77% |
| fedavg 0.25 +FT | local | all | -18.5 | [-32.1, -6.7] | 792 | 77% |
| fedavg 0.5 +FT | local | sparse | -30.9 | [-46.5, -18.2] | 112 | 86% |
| fedavg 0.5 +FT | local | rich | -19.5 | [-32.7, -7.2] | 680 | 78% |
| fedavg 0.5 +FT | local | all | -19.8 | [-33.2, -7.9] | 792 | 78% |
| fedavg 1 +FT | local | sparse | -31.0 | [-46.5, -18.0] | 112 | 84% |
| fedavg 1 +FT | local | rich | -20.2 | [-33.6, -7.9] | 680 | 77% |
| fedavg 1 +FT | local | all | -20.5 | [-33.7, -8.4] | 792 | 77% |
| fedavg 1 uniform +FT | local | sparse | -40.8 | [-57.4, -27.6] | 112 | 89% |
| fedavg 1 uniform +FT | local | rich | +11.1 | [+0.8, +21.4] | 680 | 65% |
| fedavg 1 uniform +FT | local | all | +9.8 | [-0.2, +19.8] | 792 | 66% |

Window-weighted paired difference vs CV:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| CTRV | CV | sparse | +71.0 | [+59.8, +84.6] | 112 | 1% |
| CTRV | CV | rich | +114.4 | [+103.3, +125.6] | 680 | 3% |
| CTRV | CV | all | +113.4 | [+102.7, +124.5] | 792 | 3% |
| linear fit | CV | sparse | +82.7 | [+73.2, +94.2] | 112 | 1% |
| linear fit | CV | rich | +136.0 | [+123.1, +149.2] | 680 | 1% |
| linear fit | CV | all | +134.8 | [+122.1, +147.8] | 792 | 1% |
| local | CV | sparse | +19.3 | [+4.8, +36.9] | 112 | 51% |
| local | CV | rich | -154.2 | [-191.5, -119.7] | 680 | 93% |
| local | CV | all | -150.1 | [-186.8, -115.5] | 792 | 92% |
| pooled | CV | sparse | -9.7 | [-15.6, -3.1] | 112 | 75% |
| pooled | CV | rich | -183.9 | [-221.2, -145.9] | 680 | 97% |
| pooled | CV | all | -179.8 | [-217.0, -143.2] | 792 | 96% |
| fedavg 0.25 | CV | sparse | -2.1 | [-9.3, +5.8] | 112 | 64% |
| fedavg 0.25 | CV | rich | -119.9 | [-143.7, -96.8] | 680 | 95% |
| fedavg 0.25 | CV | all | -117.1 | [-140.5, -94.4] | 792 | 94% |
| fedavg 0.5 | CV | sparse | -2.1 | [-9.3, +5.2] | 112 | 64% |
| fedavg 0.5 | CV | rich | -122.5 | [-146.8, -98.9] | 680 | 96% |
| fedavg 0.5 | CV | all | -119.7 | [-144.0, -95.8] | 792 | 95% |
| fedavg 1 | CV | sparse | +0.8 | [-6.9, +8.9] | 112 | 59% |
| fedavg 1 | CV | rich | -124.5 | [-150.3, -99.7] | 680 | 96% |
| fedavg 1 | CV | all | -121.6 | [-146.5, -98.0] | 792 | 95% |
| fedavg 1 uniform | CV | sparse | -19.8 | [-25.3, -14.8] | 112 | 87% |
| fedavg 1 uniform | CV | rich | -84.3 | [-98.6, -70.0] | 680 | 98% |
| fedavg 1 uniform | CV | all | -82.8 | [-97.4, -69.0] | 792 | 98% |
| fedavg 0.25 +FT | CV | sparse | -13.0 | [-20.3, -4.3] | 112 | 79% |
| fedavg 0.25 +FT | CV | rich | -172.4 | [-207.8, -139.8] | 680 | 98% |
| fedavg 0.25 +FT | CV | all | -168.7 | [-201.5, -135.7] | 792 | 98% |
| fedavg 0.5 +FT | CV | sparse | -11.6 | [-18.5, -3.4] | 112 | 76% |
| fedavg 0.5 +FT | CV | rich | -173.6 | [-209.3, -140.5] | 680 | 98% |
| fedavg 0.5 +FT | CV | all | -169.9 | [-203.2, -137.1] | 792 | 98% |
| fedavg 1 +FT | CV | sparse | -11.7 | [-18.9, -3.6] | 112 | 73% |
| fedavg 1 +FT | CV | rich | -174.4 | [-208.8, -140.3] | 680 | 98% |
| fedavg 1 +FT | CV | all | -170.6 | [-204.2, -138.2] | 792 | 98% |
| fedavg 1 uniform +FT | CV | sparse | -21.5 | [-28.0, -14.7] | 112 | 83% |
| fedavg 1 uniform +FT | CV | rich | -143.1 | [-174.1, -113.7] | 680 | 99% |
| fedavg 1 uniform +FT | CV | all | -140.3 | [-170.1, -112.1] | 792 | 99% |

### P2. Paired difference vs CV by group x sailing/pleasure (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| CTRV | CV | sparse, sailing/pleasure | +113.0 | [+77.4, +155.0] | 65 | 8% |
| CTRV | CV | sparse, other types | +93.2 | [+55.0, +137.6] | 47 | 4% |
| CTRV | CV | rich, sailing/pleasure | +99.5 | [+82.1, +117.8] | 224 | 8% |
| CTRV | CV | rich, other types | +110.8 | [+99.0, +127.0] | 456 | 2% |
| linear fit | CV | sparse, sailing/pleasure | +111.3 | [+79.8, +148.5] | 65 | 8% |
| linear fit | CV | sparse, other types | +120.3 | [+86.8, +158.5] | 47 | 2% |
| linear fit | CV | rich, sailing/pleasure | +108.4 | [+92.5, +125.6] | 224 | 6% |
| linear fit | CV | rich, other types | +132.0 | [+120.0, +146.3] | 456 | 2% |
| local | CV | sparse, sailing/pleasure | +74.6 | [+29.1, +139.6] | 65 | 22% |
| local | CV | sparse, other types | +9.3 | [-5.9, +27.1] | 47 | 55% |
| local | CV | rich, sailing/pleasure | +10.2 | [-5.5, +27.3] | 224 | 42% |
| local | CV | rich, other types | -88.1 | [-105.1, -71.6] | 456 | 89% |
| pooled | CV | sparse, sailing/pleasure | +12.6 | [-7.8, +40.5] | 65 | 54% |
| pooled | CV | sparse, other types | -24.1 | [-41.9, -9.8] | 47 | 72% |
| pooled | CV | rich, sailing/pleasure | -8.4 | [-19.3, +2.4] | 224 | 60% |
| pooled | CV | rich, other types | -94.1 | [-111.1, -78.5] | 456 | 91% |
| fedavg 0.25 | CV | sparse, sailing/pleasure | +21.5 | [-0.5, +48.6] | 65 | 49% |
| fedavg 0.25 | CV | sparse, other types | -16.8 | [-36.4, -1.4] | 47 | 64% |
| fedavg 0.25 | CV | rich, sailing/pleasure | -0.5 | [-11.4, +10.4] | 224 | 58% |
| fedavg 0.25 | CV | rich, other types | -66.8 | [-77.8, -56.1] | 456 | 89% |
| fedavg 0.5 | CV | sparse, sailing/pleasure | +19.9 | [-1.1, +47.2] | 65 | 49% |
| fedavg 0.5 | CV | sparse, other types | -15.3 | [-34.9, +0.8] | 47 | 62% |
| fedavg 0.5 | CV | rich, sailing/pleasure | -1.1 | [-11.7, +9.6] | 224 | 58% |
| fedavg 0.5 | CV | rich, other types | -67.7 | [-78.9, -56.7] | 456 | 89% |
| fedavg 1 | CV | sparse, sailing/pleasure | +27.4 | [+3.1, +56.8] | 65 | 46% |
| fedavg 1 | CV | sparse, other types | -14.2 | [-35.8, +2.9] | 47 | 55% |
| fedavg 1 | CV | rich, sailing/pleasure | +2.1 | [-9.8, +14.3] | 224 | 58% |
| fedavg 1 | CV | rich, other types | -67.8 | [-79.5, -56.7] | 456 | 89% |
| fedavg 1 uniform | CV | sparse, sailing/pleasure | -11.3 | [-25.3, +3.6] | 65 | 71% |
| fedavg 1 uniform | CV | sparse, other types | -33.1 | [-52.3, -14.0] | 47 | 89% |
| fedavg 1 uniform | CV | rich, sailing/pleasure | -25.1 | [-34.4, -16.3] | 224 | 77% |
| fedavg 1 uniform | CV | rich, other types | -60.1 | [-67.6, -53.0] | 456 | 96% |
| fedavg 0.25 +FT | CV | sparse, sailing/pleasure | +20.1 | [-2.0, +47.0] | 65 | 52% |
| fedavg 0.25 +FT | CV | sparse, other types | -26.4 | [-48.8, -6.0] | 47 | 81% |
| fedavg 0.25 +FT | CV | rich, sailing/pleasure | -12.5 | [-24.4, -1.1] | 224 | 62% |
| fedavg 0.25 +FT | CV | rich, other types | -102.8 | [-117.7, -87.9] | 456 | 95% |
| fedavg 0.5 +FT | CV | sparse, sailing/pleasure | +19.5 | [-1.7, +46.0] | 65 | 49% |
| fedavg 0.5 +FT | CV | sparse, other types | -24.0 | [-45.5, -4.8] | 47 | 79% |
| fedavg 0.5 +FT | CV | rich, sailing/pleasure | -12.2 | [-24.4, -0.3] | 224 | 62% |
| fedavg 0.5 +FT | CV | rich, other types | -103.0 | [-118.0, -89.0] | 456 | 95% |
| fedavg 1 +FT | CV | sparse, sailing/pleasure | +21.3 | [+0.1, +46.3] | 65 | 46% |
| fedavg 1 +FT | CV | sparse, other types | -27.1 | [-49.1, -6.5] | 47 | 79% |
| fedavg 1 +FT | CV | rich, sailing/pleasure | -9.7 | [-21.9, +2.2] | 224 | 62% |
| fedavg 1 +FT | CV | rich, other types | -103.2 | [-118.1, -88.5] | 456 | 95% |
| fedavg 1 uniform +FT | CV | sparse, sailing/pleasure | -6.8 | [-19.7, +6.0] | 65 | 62% |
| fedavg 1 uniform +FT | CV | sparse, other types | -34.0 | [-54.6, -13.8] | 47 | 85% |
| fedavg 1 uniform +FT | CV | rich, sailing/pleasure | -23.9 | [-35.1, -12.9] | 224 | 72% |
| fedavg 1 uniform +FT | CV | rich, other types | -94.5 | [-107.4, -82.4] | 456 | 97% |

### P2. Paired difference vs local by group x sailing/pleasure (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| CV | local | sparse, sailing/pleasure | -74.6 | [-140.0, -29.8] | 65 | 62% |
| CV | local | sparse, other types | -9.3 | [-26.9, +6.2] | 47 | 32% |
| CV | local | rich, sailing/pleasure | -10.2 | [-26.9, +5.4] | 224 | 47% |
| CV | local | rich, other types | +88.1 | [+72.0, +104.9] | 456 | 9% |
| CTRV | local | sparse, sailing/pleasure | +38.5 | [-35.5, +102.3] | 65 | 35% |
| CTRV | local | sparse, other types | +83.8 | [+47.8, +124.4] | 47 | 6% |
| CTRV | local | rich, sailing/pleasure | +89.4 | [+66.6, +111.5] | 224 | 13% |
| CTRV | local | rich, other types | +198.9 | [+176.4, +222.6] | 456 | 2% |
| linear fit | local | sparse, sailing/pleasure | +36.8 | [-32.2, +96.7] | 65 | 29% |
| linear fit | local | sparse, other types | +111.0 | [+75.7, +152.4] | 47 | 4% |
| linear fit | local | rich, sailing/pleasure | +98.2 | [+73.0, +123.9] | 224 | 15% |
| linear fit | local | rich, other types | +220.1 | [+197.3, +244.9] | 456 | 2% |
| pooled | local | sparse, sailing/pleasure | -62.0 | [-128.2, -8.7] | 65 | 75% |
| pooled | local | sparse, other types | -33.5 | [-57.8, -14.3] | 47 | 74% |
| pooled | local | rich, sailing/pleasure | -18.6 | [-36.9, -2.3] | 224 | 63% |
| pooled | local | rich, other types | -5.9 | [-16.8, +4.1] | 456 | 54% |
| fedavg 0.25 | local | sparse, sailing/pleasure | -53.1 | [-111.8, -3.8] | 65 | 74% |
| fedavg 0.25 | local | sparse, other types | -26.1 | [-50.5, -5.8] | 47 | 55% |
| fedavg 0.25 | local | rich, sailing/pleasure | -10.6 | [-27.4, +4.4] | 224 | 62% |
| fedavg 0.25 | local | rich, other types | +21.3 | [+10.5, +32.1] | 456 | 51% |
| fedavg 0.5 | local | sparse, sailing/pleasure | -54.7 | [-116.9, -5.8] | 65 | 72% |
| fedavg 0.5 | local | sparse, other types | -24.6 | [-49.8, -4.3] | 47 | 47% |
| fedavg 0.5 | local | rich, sailing/pleasure | -11.2 | [-27.5, +3.9] | 224 | 60% |
| fedavg 0.5 | local | rich, other types | +20.4 | [+9.7, +31.4] | 456 | 52% |
| fedavg 1 | local | sparse, sailing/pleasure | -47.2 | [-106.9, +3.9] | 65 | 72% |
| fedavg 1 | local | sparse, other types | -23.6 | [-49.3, -2.3] | 47 | 45% |
| fedavg 1 | local | rich, sailing/pleasure | -8.0 | [-24.4, +7.3] | 224 | 60% |
| fedavg 1 | local | rich, other types | +20.3 | [+9.5, +31.3] | 456 | 52% |
| fedavg 1 uniform | local | sparse, sailing/pleasure | -85.9 | [-147.2, -39.1] | 65 | 86% |
| fedavg 1 uniform | local | sparse, other types | -42.4 | [-65.1, -24.2] | 47 | 85% |
| fedavg 1 uniform | local | rich, sailing/pleasure | -35.2 | [-51.7, -21.3] | 224 | 75% |
| fedavg 1 uniform | local | rich, other types | +28.0 | [+16.1, +40.3] | 456 | 54% |
| fedavg 0.25 +FT | local | sparse, sailing/pleasure | -54.5 | [-99.8, -17.7] | 65 | 72% |
| fedavg 0.25 +FT | local | sparse, other types | -35.8 | [-58.8, -19.2] | 47 | 85% |
| fedavg 0.25 +FT | local | rich, sailing/pleasure | -22.7 | [-36.1, -11.0] | 224 | 67% |
| fedavg 0.25 +FT | local | rich, other types | -14.7 | [-21.8, -8.0] | 456 | 77% |
| fedavg 0.5 +FT | local | sparse, sailing/pleasure | -55.1 | [-101.2, -16.1] | 65 | 75% |
| fedavg 0.5 +FT | local | sparse, other types | -33.4 | [-54.9, -16.8] | 47 | 83% |
| fedavg 0.5 +FT | local | rich, sailing/pleasure | -22.4 | [-36.5, -10.4] | 224 | 68% |
| fedavg 0.5 +FT | local | rich, other types | -14.9 | [-21.8, -8.2] | 456 | 77% |
| fedavg 1 +FT | local | sparse, sailing/pleasure | -53.3 | [-102.0, -12.4] | 65 | 72% |
| fedavg 1 +FT | local | sparse, other types | -36.4 | [-58.6, -19.2] | 47 | 85% |
| fedavg 1 +FT | local | rich, sailing/pleasure | -19.9 | [-33.6, -7.7] | 224 | 65% |
| fedavg 1 +FT | local | rich, other types | -15.1 | [-22.1, -8.0] | 456 | 78% |
| fedavg 1 uniform +FT | local | sparse, sailing/pleasure | -81.3 | [-139.2, -39.7] | 65 | 83% |
| fedavg 1 uniform +FT | local | sparse, other types | -43.4 | [-62.8, -27.9] | 47 | 89% |
| fedavg 1 uniform +FT | local | rich, sailing/pleasure | -34.1 | [-48.2, -21.5] | 224 | 77% |
| fedavg 1 uniform +FT | local | rich, other types | -6.4 | [-13.4, +0.3] | 456 | 75% |

### P3. Vessels with vs without validation windows

| group | vessels | with val windows | without |
|---|---|---|---|
| sparse | 112 | 47 | 65 |
| rich | 680 | 514 | 166 |
| all | 792 | 561 | 231 |

Paired difference vs CV (vessel-equal):

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| local | CV | sparse, with val windows | +28.1 | [-3.5, +72.2] | 47 | 28% |
| local | CV | sparse, no val windows | +61.0 | [+24.6, +118.1] | 65 | 42% |
| local | CV | rich, with val windows | -74.6 | [-90.4, -59.4] | 514 | 79% |
| local | CV | rich, no val windows | +2.6 | [-15.0, +23.6] | 166 | 56% |
| pooled | CV | sparse, with val windows | -16.0 | [-37.7, +4.4] | 47 | 60% |
| pooled | CV | sparse, no val windows | +6.8 | [-11.1, +32.9] | 65 | 63% |
| pooled | CV | rich, with val windows | -79.9 | [-94.9, -66.0] | 514 | 86% |
| pooled | CV | rich, no val windows | -22.1 | [-37.9, -7.6] | 166 | 66% |
| fedavg 0.25 | CV | sparse, with val windows | -11.3 | [-34.7, +9.6] | 47 | 51% |
| fedavg 0.25 | CV | sparse, no val windows | +17.5 | [-2.4, +43.2] | 65 | 58% |
| fedavg 0.25 | CV | rich, with val windows | -55.7 | [-66.2, -45.7] | 514 | 85% |
| fedavg 0.25 | CV | rich, no val windows | -11.7 | [-24.1, +0.1] | 166 | 59% |
| fedavg 1 | CV | sparse, with val windows | -7.2 | [-33.0, +18.0] | 47 | 49% |
| fedavg 1 | CV | sparse, no val windows | +22.3 | [+1.6, +50.7] | 65 | 51% |
| fedavg 1 | CV | rich, with val windows | -56.2 | [-67.4, -45.3] | 514 | 85% |
| fedavg 1 | CV | rich, no val windows | -9.3 | [-22.3, +3.3] | 166 | 60% |
| fedavg 1 uniform | CV | sparse, with val windows | -33.0 | [-52.9, -14.7] | 47 | 77% |
| fedavg 1 uniform | CV | sparse, no val windows | -11.4 | [-24.6, +3.6] | 65 | 80% |
| fedavg 1 uniform | CV | rich, with val windows | -54.1 | [-61.4, -47.2] | 514 | 92% |
| fedavg 1 uniform | CV | rich, no val windows | -31.3 | [-40.3, -22.5] | 166 | 84% |
| fedavg 0.25 +FT | CV | sparse, with val windows | -24.3 | [-46.8, -3.6] | 47 | 74% |
| fedavg 0.25 +FT | CV | sparse, no val windows | +18.6 | [-3.7, +45.6] | 65 | 57% |
| fedavg 0.25 +FT | CV | rich, with val windows | -89.5 | [-103.0, -76.4] | 514 | 90% |
| fedavg 0.25 +FT | CV | rich, no val windows | -22.3 | [-39.1, -6.3] | 166 | 66% |
| fedavg 1 uniform +FT | CV | sparse, with val windows | -36.5 | [-55.5, -19.9] | 47 | 87% |
| fedavg 1 uniform +FT | CV | sparse, no val windows | -5.0 | [-19.2, +9.7] | 65 | 60% |
| fedavg 1 uniform +FT | CV | rich, with val windows | -84.1 | [-95.5, -73.1] | 514 | 95% |
| fedavg 1 uniform +FT | CV | rich, no val windows | -31.5 | [-46.2, -17.6] | 166 | 72% |

Paired difference vs local (vessel-equal):

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| pooled | local | sparse, with val windows | -44.1 | [-86.8, -6.0] | 47 | 64% |
| pooled | local | sparse, no val windows | -54.3 | [-114.2, -8.2] | 65 | 83% |
| pooled | local | rich, with val windows | -5.4 | [-15.2, +4.2] | 514 | 53% |
| pooled | local | rich, no val windows | -24.8 | [-46.5, -5.7] | 166 | 68% |
| fedavg 0.25 | local | sparse, with val windows | -39.4 | [-83.3, -1.1] | 47 | 62% |
| fedavg 0.25 | local | sparse, no val windows | -43.5 | [-98.7, -1.0] | 65 | 69% |
| fedavg 0.25 | local | rich, with val windows | +18.9 | [+8.5, +29.4] | 514 | 53% |
| fedavg 0.25 | local | rich, no val windows | -14.4 | [-32.8, +1.5] | 166 | 62% |
| fedavg 1 | local | sparse, with val windows | -35.3 | [-79.3, +5.1] | 47 | 60% |
| fedavg 1 | local | sparse, no val windows | -38.8 | [-93.5, +5.2] | 65 | 62% |
| fedavg 1 | local | rich, with val windows | +18.4 | [+8.1, +29.1] | 514 | 53% |
| fedavg 1 | local | rich, no val windows | -12.0 | [-30.9, +4.3] | 166 | 59% |
| fedavg 1 uniform | local | sparse, with val windows | -61.1 | [-105.4, -23.6] | 47 | 79% |
| fedavg 1 uniform | local | sparse, no val windows | -72.4 | [-127.6, -34.9] | 65 | 91% |
| fedavg 1 uniform | local | rich, with val windows | +20.4 | [+9.1, +31.7] | 514 | 56% |
| fedavg 1 uniform | local | rich, no val windows | -34.0 | [-53.1, -18.3] | 166 | 78% |
| fedavg 0.25 +FT | local | sparse, with val windows | -52.4 | [-90.0, -21.3] | 47 | 79% |
| fedavg 0.25 +FT | local | sparse, no val windows | -42.4 | [-82.6, -12.7] | 65 | 77% |
| fedavg 0.25 +FT | local | rich, with val windows | -14.9 | [-21.5, -8.4] | 514 | 74% |
| fedavg 0.25 +FT | local | rich, no val windows | -25.0 | [-41.1, -11.5] | 166 | 72% |
| fedavg 1 uniform +FT | local | sparse, with val windows | -64.6 | [-106.1, -31.5] | 47 | 89% |
| fedavg 1 uniform +FT | local | sparse, no val windows | -66.0 | [-119.0, -33.4] | 65 | 83% |
| fedavg 1 uniform +FT | local | rich, with val windows | -9.5 | [-16.8, -2.7] | 514 | 75% |
| fedavg 1 uniform +FT | local | rich, no val windows | -34.1 | [-51.4, -20.4] | 166 | 78% |

### P4. Direct contrasts for statements in the discussion (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| fedavg 1 uniform | fedavg 1 | sparse | -30.4 | [-41.8, -19.9] | 112 | 86% |
| fedavg 1 uniform | fedavg 1 | rich | -3.8 | [-8.2, +0.5] | 680 | 61% |
| fedavg 1 uniform | fedavg 1 | all | -7.6 | [-11.6, -3.5] | 792 | 64% |
| fedavg 1 uniform | pooled | sparse | -17.6 | [-27.8, -8.6] | 112 | 76% |
| fedavg 1 uniform | pooled | rich | +17.3 | [+10.0, +24.7] | 680 | 57% |
| fedavg 1 uniform | pooled | all | +12.3 | [+6.1, +18.9] | 792 | 60% |
| fedavg 1 uniform +FT | fedavg 1 +FT | sparse | -19.2 | [-30.0, -10.2] | 112 | 83% |
| fedavg 1 uniform +FT | fedavg 1 +FT | rich | +1.1 | [-2.3, +4.4] | 680 | 53% |
| fedavg 1 uniform +FT | fedavg 1 +FT | all | -1.8 | [-5.0, +1.4] | 792 | 57% |
| fedavg 0.25 +FT | pooled | sparse | +3.4 | [-8.6, +17.3] | 112 | 54% |
| fedavg 0.25 +FT | pooled | rich | -7.2 | [-11.8, -2.5] | 680 | 71% |
| fedavg 0.25 +FT | pooled | all | -5.7 | [-10.1, -1.4] | 792 | 68% |
| fedavg 1 uniform +FT | pooled | sparse | -15.4 | [-30.1, -3.3] | 112 | 69% |
| fedavg 1 uniform +FT | pooled | rich | -5.4 | [-11.4, +0.6] | 680 | 75% |
| fedavg 1 uniform +FT | pooled | all | -6.8 | [-12.3, -1.4] | 792 | 74% |
| fedavg 0.25 +FT | fedavg 0.25 | sparse | -4.8 | [-15.4, +6.1] | 112 | 56% |
| fedavg 0.25 +FT | fedavg 0.25 | rich | -28.1 | [-33.2, -23.4] | 680 | 80% |
| fedavg 0.25 +FT | fedavg 0.25 | all | -24.8 | [-29.4, -20.5] | 792 | 76% |
| fedavg 0.25 | fedavg 1 | sparse | -4.5 | [-7.6, -1.6] | 112 | 71% |
| fedavg 0.25 | fedavg 1 | rich | -0.2 | [-1.0, +0.6] | 680 | 53% |
| fedavg 0.25 | fedavg 1 | all | -0.8 | [-1.7, +0.0] | 792 | 56% |

Same contrasts, window-weighted:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| fedavg 1 uniform | fedavg 1 | sparse | -20.6 | [-26.9, -15.2] | 112 | 86% |
| fedavg 1 uniform | fedavg 1 | rich | +40.2 | [+28.7, +51.9] | 680 | 26% |
| fedavg 1 uniform | fedavg 1 | all | +38.7 | [+27.6, +50.3] | 792 | 28% |
| fedavg 1 uniform | pooled | sparse | -10.1 | [-14.9, -6.3] | 112 | 69% |
| fedavg 1 uniform | pooled | rich | +99.6 | [+75.4, +124.8] | 680 | 28% |
| fedavg 1 uniform | pooled | all | +97.0 | [+73.3, +121.2] | 792 | 29% |
| fedavg 1 uniform +FT | fedavg 1 +FT | sparse | -9.9 | [-13.6, -6.8] | 112 | 85% |
| fedavg 1 uniform +FT | fedavg 1 +FT | rich | +31.3 | [+23.3, +39.3] | 680 | 22% |
| fedavg 1 uniform +FT | fedavg 1 +FT | all | +30.3 | [+22.6, +38.3] | 792 | 24% |
| fedavg 0.25 +FT | pooled | sparse | -3.3 | [-7.6, +1.5] | 112 | 67% |
| fedavg 0.25 +FT | pooled | rich | +11.5 | [+1.2, +22.3] | 680 | 72% |
| fedavg 0.25 +FT | pooled | all | +11.2 | [+1.0, +21.6] | 792 | 72% |
| fedavg 1 uniform +FT | pooled | sparse | -11.8 | [-17.1, -6.7] | 112 | 73% |
| fedavg 1 uniform +FT | pooled | rich | +40.8 | [+23.8, +58.3] | 680 | 68% |
| fedavg 1 uniform +FT | pooled | all | +39.6 | [+23.0, +56.9] | 792 | 68% |
| fedavg 0.25 +FT | fedavg 0.25 | sparse | -10.9 | [-16.6, -5.1] | 112 | 72% |
| fedavg 0.25 +FT | fedavg 0.25 | rich | -52.5 | [-66.2, -40.0] | 680 | 96% |
| fedavg 0.25 +FT | fedavg 0.25 | all | -51.5 | [-64.7, -39.4] | 792 | 95% |
| fedavg 0.25 | fedavg 1 | sparse | -2.8 | [-4.2, -1.5] | 112 | 83% |
| fedavg 0.25 | fedavg 1 | rich | +4.6 | [+3.2, +6.2] | 680 | 36% |
| fedavg 0.25 | fedavg 1 | all | +4.4 | [+3.0, +6.0] | 792 | 37% |

## Equal cumulative client updates

Seeds per configuration: CV 1, CTRV 1, linear fit 1, local 5, pooled 5, fedavg 0.25 5, fedavg 0.5 5, fedavg 1 5, fedavg 1 uniform 5, fedavg 0.25 +FT 5, fedavg 0.5 +FT 5, fedavg 1 +FT 5, fedavg 1 uniform +FT 5

### P1. Window-weighted error (each test forecast counts equally)

| method | vessel-equal all | window-weighted all | window-weighted sparse | window-weighted rich |
|---|---|---|---|---|
| CV | 450.2 | 563.2 | 254.0 | 570.5 |
| CTRV | 556.9 | 676.6 | 325.1 | 684.9 |
| linear fit | 573.1 | 697.9 | 336.7 | 706.5 |
| local | 409.0 | 413.1 | 273.3 | 416.4 |
| pooled | 393.3 | 383.3 | 244.3 | 386.7 |
| fedavg 0.25 | 410.8 | 442.5 | 250.0 | 447.1 |
| fedavg 0.5 | 411.1 | 440.3 | 251.2 | 444.9 |
| fedavg 1 | 413.2 | 441.6 | 254.8 | 446.1 |
| fedavg 1 uniform | 405.6 | 480.4 | 234.2 | 486.2 |
| fedavg 0.25 +FT | 387.5 | 394.6 | 241.0 | 398.3 |
| fedavg 0.5 +FT | 387.4 | 392.7 | 241.3 | 396.3 |
| fedavg 1 +FT | 388.2 | 392.6 | 242.3 | 396.2 |
| fedavg 1 uniform +FT | 386.4 | 422.9 | 232.5 | 427.4 |

Test-window share by vessel type (what the window-weighted metric is dominated by):

| type | vessels | test windows | share of windows |
|---|---|---|---|
| passenger/ferry | 162 | 401111 | 39.7% |
| towing | 138 | 336054 | 33.3% |
| other | 65 | 93416 | 9.2% |
| tug | 18 | 43071 | 4.3% |
| special craft | 36 | 38355 | 3.8% |
| sailing/pleasure | 289 | 37043 | 3.7% |
| cargo | 42 | 30419 | 3.0% |
| high-speed craft | 4 | 12720 | 1.3% |
| tanker | 15 | 8155 | 0.8% |
| dredge/dive/military | 8 | 7638 | 0.8% |
| unknown | 11 | 1573 | 0.2% |
| fishing | 4 | 527 | 0.1% |

Window-weighted paired difference vs local:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| CV | local | sparse | -19.3 | [-37.7, -4.7] | 112 | 40% |
| CV | local | rich | +154.2 | [+119.2, +190.7] | 680 | 5% |
| CV | local | all | +150.1 | [+116.2, +186.7] | 792 | 6% |
| CTRV | local | sparse | +51.8 | [+33.3, +69.8] | 112 | 10% |
| CTRV | local | rich | +268.6 | [+227.9, +310.5] | 680 | 0% |
| CTRV | local | all | +263.5 | [+223.1, +305.0] | 792 | 0% |
| linear fit | local | sparse | +63.4 | [+44.8, +81.3] | 112 | 7% |
| linear fit | local | rich | +290.2 | [+247.0, +336.4] | 680 | 0% |
| linear fit | local | all | +284.9 | [+241.5, +330.6] | 792 | 0% |
| pooled | local | sparse | -29.0 | [-46.2, -14.6] | 112 | 79% |
| pooled | local | rich | -29.7 | [-52.8, -9.3] | 680 | 57% |
| pooled | local | all | -29.7 | [-51.8, -9.3] | 792 | 57% |
| fedavg 0.25 | local | sparse | -23.3 | [-41.7, -7.7] | 112 | 66% |
| fedavg 0.25 | local | rich | +30.7 | [+10.9, +51.7] | 680 | 58% |
| fedavg 0.25 | local | all | +29.4 | [+9.2, +49.5] | 792 | 59% |
| fedavg 0.5 | local | sparse | -22.1 | [-40.6, -6.4] | 112 | 57% |
| fedavg 0.5 | local | rich | +28.5 | [+8.4, +48.7] | 680 | 61% |
| fedavg 0.5 | local | all | +27.3 | [+7.0, +48.1] | 792 | 61% |
| fedavg 1 | local | sparse | -18.5 | [-36.9, -2.7] | 112 | 51% |
| fedavg 1 | local | rich | +29.7 | [+9.1, +50.5] | 680 | 57% |
| fedavg 1 | local | all | +28.6 | [+8.6, +49.1] | 792 | 57% |
| fedavg 1 uniform | local | sparse | -39.1 | [-57.1, -24.3] | 112 | 87% |
| fedavg 1 uniform | local | rich | +69.8 | [+46.5, +96.1] | 680 | 44% |
| fedavg 1 uniform | local | all | +67.3 | [+43.6, +92.3] | 792 | 45% |
| fedavg 0.25 +FT | local | sparse | -32.3 | [-47.0, -19.5] | 112 | 86% |
| fedavg 0.25 +FT | local | rich | -18.1 | [-31.4, -6.0] | 680 | 77% |
| fedavg 0.25 +FT | local | all | -18.5 | [-31.4, -6.5] | 792 | 78% |
| fedavg 0.5 +FT | local | sparse | -32.0 | [-47.5, -19.2] | 112 | 85% |
| fedavg 0.5 +FT | local | rich | -20.1 | [-33.5, -7.4] | 680 | 78% |
| fedavg 0.5 +FT | local | all | -20.4 | [-33.6, -8.2] | 792 | 78% |
| fedavg 1 +FT | local | sparse | -31.0 | [-46.7, -17.8] | 112 | 84% |
| fedavg 1 +FT | local | rich | -20.2 | [-33.9, -7.8] | 680 | 77% |
| fedavg 1 +FT | local | all | -20.5 | [-33.6, -8.6] | 792 | 77% |
| fedavg 1 uniform +FT | local | sparse | -40.8 | [-57.1, -27.4] | 112 | 89% |
| fedavg 1 uniform +FT | local | rich | +11.1 | [+0.6, +21.1] | 680 | 65% |
| fedavg 1 uniform +FT | local | all | +9.8 | [-0.4, +20.0] | 792 | 66% |

Window-weighted paired difference vs CV:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| CTRV | CV | sparse | +71.0 | [+59.7, +84.8] | 112 | 1% |
| CTRV | CV | rich | +114.4 | [+103.5, +125.5] | 680 | 3% |
| CTRV | CV | all | +113.4 | [+102.5, +124.2] | 792 | 3% |
| linear fit | CV | sparse | +82.7 | [+73.1, +93.9] | 112 | 1% |
| linear fit | CV | rich | +136.0 | [+122.8, +149.2] | 680 | 1% |
| linear fit | CV | all | +134.8 | [+121.9, +148.1] | 792 | 1% |
| local | CV | sparse | +19.3 | [+4.6, +37.6] | 112 | 51% |
| local | CV | rich | -154.2 | [-192.1, -118.6] | 680 | 93% |
| local | CV | all | -150.1 | [-187.6, -115.8] | 792 | 92% |
| pooled | CV | sparse | -9.7 | [-15.7, -3.1] | 112 | 75% |
| pooled | CV | rich | -183.9 | [-220.5, -145.5] | 680 | 97% |
| pooled | CV | all | -179.8 | [-216.4, -142.9] | 792 | 96% |
| fedavg 0.25 | CV | sparse | -4.0 | [-10.8, +3.3] | 112 | 67% |
| fedavg 0.25 | CV | rich | -123.5 | [-148.6, -99.6] | 680 | 97% |
| fedavg 0.25 | CV | all | -120.7 | [-144.5, -97.3] | 792 | 96% |
| fedavg 0.5 | CV | sparse | -2.8 | [-10.0, +4.6] | 112 | 65% |
| fedavg 0.5 | CV | rich | -125.7 | [-151.5, -101.1] | 680 | 96% |
| fedavg 0.5 | CV | all | -122.8 | [-147.1, -99.1] | 792 | 96% |
| fedavg 1 | CV | sparse | +0.8 | [-6.9, +8.7] | 112 | 59% |
| fedavg 1 | CV | rich | -124.5 | [-149.7, -100.0] | 680 | 96% |
| fedavg 1 | CV | all | -121.6 | [-146.0, -97.7] | 792 | 95% |
| fedavg 1 uniform | CV | sparse | -19.8 | [-25.3, -14.8] | 112 | 87% |
| fedavg 1 uniform | CV | rich | -84.3 | [-99.5, -70.0] | 680 | 98% |
| fedavg 1 uniform | CV | all | -82.8 | [-97.0, -68.6] | 792 | 98% |
| fedavg 0.25 +FT | CV | sparse | -13.0 | [-20.6, -4.0] | 112 | 78% |
| fedavg 0.25 +FT | CV | rich | -172.3 | [-206.6, -138.9] | 680 | 98% |
| fedavg 0.25 +FT | CV | all | -168.6 | [-204.3, -137.0] | 792 | 98% |
| fedavg 0.5 +FT | CV | sparse | -12.7 | [-19.5, -5.0] | 112 | 77% |
| fedavg 0.5 +FT | CV | rich | -174.2 | [-208.5, -141.0] | 680 | 98% |
| fedavg 0.5 +FT | CV | all | -170.5 | [-205.1, -138.3] | 792 | 98% |
| fedavg 1 +FT | CV | sparse | -11.7 | [-18.8, -3.6] | 112 | 73% |
| fedavg 1 +FT | CV | rich | -174.4 | [-210.7, -142.2] | 680 | 98% |
| fedavg 1 +FT | CV | all | -170.6 | [-205.4, -138.0] | 792 | 98% |
| fedavg 1 uniform +FT | CV | sparse | -21.5 | [-28.1, -14.7] | 112 | 83% |
| fedavg 1 uniform +FT | CV | rich | -143.1 | [-173.9, -114.5] | 680 | 99% |
| fedavg 1 uniform +FT | CV | all | -140.3 | [-170.4, -111.9] | 792 | 99% |

### P2. Paired difference vs CV by group x sailing/pleasure (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| CTRV | CV | sparse, sailing/pleasure | +113.0 | [+77.6, +155.8] | 65 | 8% |
| CTRV | CV | sparse, other types | +93.2 | [+55.0, +137.7] | 47 | 4% |
| CTRV | CV | rich, sailing/pleasure | +99.5 | [+81.6, +118.2] | 224 | 8% |
| CTRV | CV | rich, other types | +110.8 | [+99.1, +126.7] | 456 | 2% |
| linear fit | CV | sparse, sailing/pleasure | +111.3 | [+79.1, +147.0] | 65 | 8% |
| linear fit | CV | sparse, other types | +120.3 | [+86.5, +161.0] | 47 | 2% |
| linear fit | CV | rich, sailing/pleasure | +108.4 | [+92.5, +125.4] | 224 | 6% |
| linear fit | CV | rich, other types | +132.0 | [+120.3, +146.6] | 456 | 2% |
| local | CV | sparse, sailing/pleasure | +74.6 | [+30.0, +138.7] | 65 | 22% |
| local | CV | sparse, other types | +9.3 | [-6.4, +27.1] | 47 | 55% |
| local | CV | rich, sailing/pleasure | +10.2 | [-5.2, +28.0] | 224 | 42% |
| local | CV | rich, other types | -88.1 | [-105.1, -72.3] | 456 | 89% |
| pooled | CV | sparse, sailing/pleasure | +12.6 | [-7.7, +40.7] | 65 | 54% |
| pooled | CV | sparse, other types | -24.1 | [-41.6, -9.8] | 47 | 72% |
| pooled | CV | rich, sailing/pleasure | -8.4 | [-19.2, +2.6] | 224 | 60% |
| pooled | CV | rich, other types | -94.1 | [-110.3, -78.7] | 456 | 91% |
| fedavg 0.25 | CV | sparse, sailing/pleasure | +20.1 | [-1.6, +46.1] | 65 | 51% |
| fedavg 0.25 | CV | sparse, other types | -18.1 | [-36.4, -3.2] | 47 | 64% |
| fedavg 0.25 | CV | rich, sailing/pleasure | -0.7 | [-11.7, +10.7] | 224 | 60% |
| fedavg 0.25 | CV | rich, other types | -69.0 | [-80.5, -58.1] | 456 | 90% |
| fedavg 0.5 | CV | sparse, sailing/pleasure | +23.1 | [+0.8, +52.7] | 65 | 51% |
| fedavg 0.5 | CV | sparse, other types | -15.9 | [-36.1, +0.2] | 47 | 62% |
| fedavg 0.5 | CV | rich, sailing/pleasure | -0.3 | [-11.5, +11.2] | 224 | 59% |
| fedavg 0.5 | CV | rich, other types | -69.4 | [-80.9, -58.5] | 456 | 90% |
| fedavg 1 | CV | sparse, sailing/pleasure | +27.4 | [+3.3, +56.7] | 65 | 46% |
| fedavg 1 | CV | sparse, other types | -14.2 | [-34.7, +3.0] | 47 | 55% |
| fedavg 1 | CV | rich, sailing/pleasure | +2.1 | [-9.7, +14.3] | 224 | 58% |
| fedavg 1 | CV | rich, other types | -67.8 | [-79.1, -56.4] | 456 | 89% |
| fedavg 1 uniform | CV | sparse, sailing/pleasure | -11.3 | [-24.9, +4.0] | 65 | 71% |
| fedavg 1 uniform | CV | sparse, other types | -33.1 | [-53.3, -13.7] | 47 | 89% |
| fedavg 1 uniform | CV | rich, sailing/pleasure | -25.1 | [-34.2, -16.2] | 224 | 77% |
| fedavg 1 uniform | CV | rich, other types | -60.1 | [-67.7, -53.1] | 456 | 96% |
| fedavg 0.25 +FT | CV | sparse, sailing/pleasure | +19.4 | [-1.6, +45.6] | 65 | 52% |
| fedavg 0.25 +FT | CV | sparse, other types | -25.8 | [-45.5, -7.3] | 47 | 81% |
| fedavg 0.25 +FT | CV | rich, sailing/pleasure | -13.0 | [-24.3, -2.0] | 224 | 64% |
| fedavg 0.25 +FT | CV | rich, other types | -102.6 | [-117.3, -88.5] | 456 | 95% |
| fedavg 0.5 +FT | CV | sparse, sailing/pleasure | +18.5 | [-2.4, +43.3] | 65 | 52% |
| fedavg 0.5 +FT | CV | sparse, other types | -28.1 | [-48.5, -10.1] | 47 | 79% |
| fedavg 0.5 +FT | CV | rich, sailing/pleasure | -11.6 | [-23.4, +0.4] | 224 | 63% |
| fedavg 0.5 +FT | CV | rich, other types | -103.2 | [-118.7, -89.0] | 456 | 95% |
| fedavg 1 +FT | CV | sparse, sailing/pleasure | +21.3 | [+0.2, +46.2] | 65 | 46% |
| fedavg 1 +FT | CV | sparse, other types | -27.1 | [-49.1, -7.1] | 47 | 79% |
| fedavg 1 +FT | CV | rich, sailing/pleasure | -9.7 | [-21.9, +2.8] | 224 | 62% |
| fedavg 1 +FT | CV | rich, other types | -103.2 | [-118.8, -88.7] | 456 | 95% |
| fedavg 1 uniform +FT | CV | sparse, sailing/pleasure | -6.8 | [-19.5, +6.0] | 65 | 62% |
| fedavg 1 uniform +FT | CV | sparse, other types | -34.0 | [-54.3, -13.6] | 47 | 85% |
| fedavg 1 uniform +FT | CV | rich, sailing/pleasure | -23.9 | [-35.4, -12.9] | 224 | 72% |
| fedavg 1 uniform +FT | CV | rich, other types | -94.5 | [-107.4, -82.5] | 456 | 97% |

### P2. Paired difference vs local by group x sailing/pleasure (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| CV | local | sparse, sailing/pleasure | -74.6 | [-139.9, -29.7] | 65 | 62% |
| CV | local | sparse, other types | -9.3 | [-26.7, +6.3] | 47 | 32% |
| CV | local | rich, sailing/pleasure | -10.2 | [-27.8, +5.5] | 224 | 47% |
| CV | local | rich, other types | +88.1 | [+71.9, +105.4] | 456 | 9% |
| CTRV | local | sparse, sailing/pleasure | +38.5 | [-35.9, +102.2] | 65 | 35% |
| CTRV | local | sparse, other types | +83.8 | [+47.4, +123.0] | 47 | 6% |
| CTRV | local | rich, sailing/pleasure | +89.4 | [+66.9, +111.6] | 224 | 13% |
| CTRV | local | rich, other types | +198.9 | [+177.2, +222.7] | 456 | 2% |
| linear fit | local | sparse, sailing/pleasure | +36.8 | [-35.8, +95.3] | 65 | 29% |
| linear fit | local | sparse, other types | +111.0 | [+75.5, +152.9] | 47 | 4% |
| linear fit | local | rich, sailing/pleasure | +98.2 | [+73.7, +123.0] | 224 | 15% |
| linear fit | local | rich, other types | +220.1 | [+197.2, +244.7] | 456 | 2% |
| pooled | local | sparse, sailing/pleasure | -62.0 | [-129.2, -9.6] | 65 | 75% |
| pooled | local | sparse, other types | -33.5 | [-56.8, -14.8] | 47 | 74% |
| pooled | local | rich, sailing/pleasure | -18.6 | [-36.2, -2.2] | 224 | 63% |
| pooled | local | rich, other types | -5.9 | [-16.3, +3.9] | 456 | 54% |
| fedavg 0.25 | local | sparse, sailing/pleasure | -54.5 | [-112.4, -5.4] | 65 | 74% |
| fedavg 0.25 | local | sparse, other types | -27.4 | [-51.6, -7.5] | 47 | 57% |
| fedavg 0.25 | local | rich, sailing/pleasure | -10.8 | [-26.8, +4.2] | 224 | 62% |
| fedavg 0.25 | local | rich, other types | +19.1 | [+8.5, +29.8] | 456 | 54% |
| fedavg 0.5 | local | sparse, sailing/pleasure | -51.5 | [-110.5, -1.3] | 65 | 74% |
| fedavg 0.5 | local | sparse, other types | -25.3 | [-50.8, -3.8] | 47 | 49% |
| fedavg 0.5 | local | rich, sailing/pleasure | -10.5 | [-27.2, +4.8] | 224 | 61% |
| fedavg 0.5 | local | rich, other types | +18.7 | [+7.8, +29.5] | 456 | 55% |
| fedavg 1 | local | sparse, sailing/pleasure | -47.2 | [-106.7, +2.9] | 65 | 72% |
| fedavg 1 | local | sparse, other types | -23.6 | [-50.0, -2.4] | 47 | 45% |
| fedavg 1 | local | rich, sailing/pleasure | -8.0 | [-24.7, +7.4] | 224 | 60% |
| fedavg 1 | local | rich, other types | +20.3 | [+9.1, +31.2] | 456 | 52% |
| fedavg 1 uniform | local | sparse, sailing/pleasure | -85.9 | [-149.0, -40.0] | 65 | 86% |
| fedavg 1 uniform | local | sparse, other types | -42.4 | [-65.8, -24.3] | 47 | 85% |
| fedavg 1 uniform | local | rich, sailing/pleasure | -35.2 | [-51.5, -21.2] | 224 | 75% |
| fedavg 1 uniform | local | rich, other types | +28.0 | [+16.3, +39.7] | 456 | 54% |
| fedavg 0.25 +FT | local | sparse, sailing/pleasure | -55.2 | [-100.7, -19.4] | 65 | 78% |
| fedavg 0.25 +FT | local | sparse, other types | -35.1 | [-54.7, -19.6] | 47 | 85% |
| fedavg 0.25 +FT | local | rich, sailing/pleasure | -23.2 | [-37.2, -11.3] | 224 | 69% |
| fedavg 0.25 +FT | local | rich, other types | -14.4 | [-21.4, -7.4] | 456 | 77% |
| fedavg 0.5 +FT | local | sparse, sailing/pleasure | -56.1 | [-105.0, -17.3] | 65 | 75% |
| fedavg 0.5 +FT | local | sparse, other types | -37.4 | [-60.6, -19.1] | 47 | 81% |
| fedavg 0.5 +FT | local | rich, sailing/pleasure | -21.7 | [-35.5, -9.4] | 224 | 67% |
| fedavg 0.5 +FT | local | rich, other types | -15.1 | [-22.0, -8.0] | 456 | 77% |
| fedavg 1 +FT | local | sparse, sailing/pleasure | -53.3 | [-103.3, -14.3] | 65 | 72% |
| fedavg 1 +FT | local | sparse, other types | -36.4 | [-58.6, -18.9] | 47 | 85% |
| fedavg 1 +FT | local | rich, sailing/pleasure | -19.9 | [-33.9, -7.7] | 224 | 65% |
| fedavg 1 +FT | local | rich, other types | -15.1 | [-22.2, -7.9] | 456 | 78% |
| fedavg 1 uniform +FT | local | sparse, sailing/pleasure | -81.3 | [-141.1, -39.0] | 65 | 83% |
| fedavg 1 uniform +FT | local | sparse, other types | -43.4 | [-62.9, -28.3] | 47 | 89% |
| fedavg 1 uniform +FT | local | rich, sailing/pleasure | -34.1 | [-48.2, -21.7] | 224 | 77% |
| fedavg 1 uniform +FT | local | rich, other types | -6.4 | [-13.5, +0.2] | 456 | 75% |

### P3. Vessels with vs without validation windows

| group | vessels | with val windows | without |
|---|---|---|---|
| sparse | 112 | 47 | 65 |
| rich | 680 | 514 | 166 |
| all | 792 | 561 | 231 |

Paired difference vs CV (vessel-equal):

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| local | CV | sparse, with val windows | +28.1 | [-3.7, +70.7] | 47 | 28% |
| local | CV | sparse, no val windows | +61.0 | [+24.7, +119.1] | 65 | 42% |
| local | CV | rich, with val windows | -74.6 | [-90.4, -59.1] | 514 | 79% |
| local | CV | rich, no val windows | +2.6 | [-15.1, +23.4] | 166 | 56% |
| pooled | CV | sparse, with val windows | -16.0 | [-38.1, +4.5] | 47 | 60% |
| pooled | CV | sparse, no val windows | +6.8 | [-11.2, +34.1] | 65 | 63% |
| pooled | CV | rich, with val windows | -79.9 | [-95.0, -65.8] | 514 | 86% |
| pooled | CV | rich, no val windows | -22.1 | [-37.6, -7.9] | 166 | 66% |
| fedavg 0.25 | CV | sparse, with val windows | -11.7 | [-34.5, +9.0] | 47 | 51% |
| fedavg 0.25 | CV | sparse, no val windows | +15.5 | [-3.9, +41.5] | 65 | 60% |
| fedavg 0.25 | CV | rich, with val windows | -57.4 | [-68.0, -47.2] | 514 | 86% |
| fedavg 0.25 | CV | rich, no val windows | -12.8 | [-25.2, -0.6] | 166 | 61% |
| fedavg 1 | CV | sparse, with val windows | -7.2 | [-33.3, +17.7] | 47 | 49% |
| fedavg 1 | CV | sparse, no val windows | +22.3 | [+1.7, +49.9] | 65 | 51% |
| fedavg 1 | CV | rich, with val windows | -56.2 | [-67.3, -45.5] | 514 | 85% |
| fedavg 1 | CV | rich, no val windows | -9.3 | [-22.4, +3.9] | 166 | 60% |
| fedavg 1 uniform | CV | sparse, with val windows | -33.0 | [-53.2, -15.0] | 47 | 77% |
| fedavg 1 uniform | CV | sparse, no val windows | -11.4 | [-24.7, +3.7] | 65 | 80% |
| fedavg 1 uniform | CV | rich, with val windows | -54.1 | [-61.5, -47.1] | 514 | 92% |
| fedavg 1 uniform | CV | rich, no val windows | -31.3 | [-40.6, -22.6] | 166 | 84% |
| fedavg 0.25 +FT | CV | sparse, with val windows | -21.6 | [-42.5, -1.0] | 47 | 74% |
| fedavg 0.25 +FT | CV | sparse, no val windows | +16.4 | [-4.7, +42.1] | 65 | 57% |
| fedavg 0.25 +FT | CV | rich, with val windows | -89.2 | [-102.9, -76.3] | 514 | 90% |
| fedavg 0.25 +FT | CV | rich, no val windows | -23.2 | [-39.1, -8.3] | 166 | 69% |
| fedavg 1 uniform +FT | CV | sparse, with val windows | -36.5 | [-55.9, -19.9] | 47 | 87% |
| fedavg 1 uniform +FT | CV | sparse, no val windows | -5.0 | [-19.2, +10.2] | 65 | 60% |
| fedavg 1 uniform +FT | CV | rich, with val windows | -84.1 | [-95.7, -73.1] | 514 | 95% |
| fedavg 1 uniform +FT | CV | rich, no val windows | -31.5 | [-46.2, -17.2] | 166 | 72% |

Paired difference vs local (vessel-equal):

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| pooled | local | sparse, with val windows | -44.1 | [-87.3, -5.8] | 47 | 64% |
| pooled | local | sparse, no val windows | -54.3 | [-114.9, -8.4] | 65 | 83% |
| pooled | local | rich, with val windows | -5.4 | [-15.5, +3.9] | 514 | 53% |
| pooled | local | rich, no val windows | -24.8 | [-46.3, -5.9] | 166 | 68% |
| fedavg 0.25 | local | sparse, with val windows | -39.8 | [-83.6, -2.9] | 47 | 64% |
| fedavg 0.25 | local | sparse, no val windows | -45.5 | [-99.4, -2.7] | 65 | 69% |
| fedavg 0.25 | local | rich, with val windows | +17.2 | [+7.0, +27.4] | 514 | 55% |
| fedavg 0.25 | local | rich, no val windows | -15.4 | [-34.0, +1.2] | 166 | 62% |
| fedavg 1 | local | sparse, with val windows | -35.3 | [-80.2, +4.6] | 47 | 60% |
| fedavg 1 | local | sparse, no val windows | -38.8 | [-93.2, +4.5] | 65 | 62% |
| fedavg 1 | local | rich, with val windows | +18.4 | [+7.6, +29.0] | 514 | 53% |
| fedavg 1 | local | rich, no val windows | -12.0 | [-31.2, +3.9] | 166 | 59% |
| fedavg 1 uniform | local | sparse, with val windows | -61.1 | [-106.7, -24.1] | 47 | 79% |
| fedavg 1 uniform | local | sparse, no val windows | -72.4 | [-128.4, -35.0] | 65 | 91% |
| fedavg 1 uniform | local | rich, with val windows | +20.4 | [+9.1, +31.8] | 514 | 56% |
| fedavg 1 uniform | local | rich, no val windows | -34.0 | [-52.7, -18.4] | 166 | 78% |
| fedavg 0.25 +FT | local | sparse, with val windows | -49.7 | [-84.4, -19.8] | 47 | 81% |
| fedavg 0.25 +FT | local | sparse, no val windows | -44.6 | [-87.6, -14.2] | 65 | 82% |
| fedavg 0.25 +FT | local | rich, with val windows | -14.6 | [-21.5, -7.9] | 514 | 75% |
| fedavg 0.25 +FT | local | rich, no val windows | -25.8 | [-42.2, -12.2] | 166 | 74% |
| fedavg 1 uniform +FT | local | sparse, with val windows | -64.6 | [-105.5, -32.2] | 47 | 89% |
| fedavg 1 uniform +FT | local | sparse, no val windows | -66.0 | [-118.4, -33.2] | 65 | 83% |
| fedavg 1 uniform +FT | local | rich, with val windows | -9.5 | [-16.7, -2.8] | 514 | 75% |
| fedavg 1 uniform +FT | local | rich, no val windows | -34.1 | [-50.7, -20.6] | 166 | 78% |

### P4. Direct contrasts for statements in the discussion (vessel-equal)

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of vessels improved |
|---|---|---|---|---|---|---|
| fedavg 1 uniform | fedavg 1 | sparse | -30.4 | [-41.9, -20.1] | 112 | 86% |
| fedavg 1 uniform | fedavg 1 | rich | -3.8 | [-8.1, +0.5] | 680 | 61% |
| fedavg 1 uniform | fedavg 1 | all | -7.6 | [-11.5, -3.5] | 792 | 64% |
| fedavg 1 uniform | pooled | sparse | -17.6 | [-27.9, -8.7] | 112 | 76% |
| fedavg 1 uniform | pooled | rich | +17.3 | [+10.2, +24.7] | 680 | 57% |
| fedavg 1 uniform | pooled | all | +12.3 | [+5.9, +19.0] | 792 | 60% |
| fedavg 1 uniform +FT | fedavg 1 +FT | sparse | -19.2 | [-29.8, -10.1] | 112 | 83% |
| fedavg 1 uniform +FT | fedavg 1 +FT | rich | +1.1 | [-2.3, +4.3] | 680 | 53% |
| fedavg 1 uniform +FT | fedavg 1 +FT | all | -1.8 | [-5.1, +1.4] | 792 | 57% |
| fedavg 0.25 +FT | pooled | sparse | +3.3 | [-8.6, +16.6] | 112 | 55% |
| fedavg 0.25 +FT | pooled | rich | -7.2 | [-11.6, -2.8] | 680 | 72% |
| fedavg 0.25 +FT | pooled | all | -5.7 | [-10.0, -1.6] | 792 | 70% |
| fedavg 1 uniform +FT | pooled | sparse | -15.4 | [-30.5, -3.2] | 112 | 69% |
| fedavg 1 uniform +FT | pooled | rich | -5.4 | [-11.4, +0.5] | 680 | 75% |
| fedavg 1 uniform +FT | pooled | all | -6.8 | [-12.3, -1.4] | 792 | 74% |
| fedavg 0.25 +FT | fedavg 0.25 | sparse | -3.6 | [-14.4, +7.6] | 112 | 56% |
| fedavg 0.25 +FT | fedavg 0.25 | rich | -26.6 | [-31.2, -22.1] | 680 | 79% |
| fedavg 0.25 +FT | fedavg 0.25 | all | -23.3 | [-27.6, -19.1] | 792 | 76% |
| fedavg 0.25 | fedavg 1 | sparse | -5.8 | [-8.7, -3.2] | 112 | 76% |
| fedavg 0.25 | fedavg 1 | rich | -1.8 | [-2.7, -0.8] | 680 | 69% |
| fedavg 0.25 | fedavg 1 | all | -2.3 | [-3.2, -1.4] | 792 | 70% |

Same contrasts, window-weighted:

| method | reference | group | mean diff [m] | 95 % CI | vessels | share of windows on improved vessels |
|---|---|---|---|---|---|---|
| fedavg 1 uniform | fedavg 1 | sparse | -20.6 | [-27.0, -15.3] | 112 | 86% |
| fedavg 1 uniform | fedavg 1 | rich | +40.2 | [+28.8, +52.2] | 680 | 26% |
| fedavg 1 uniform | fedavg 1 | all | +38.7 | [+27.7, +50.3] | 792 | 28% |
| fedavg 1 uniform | pooled | sparse | -10.1 | [-14.8, -6.4] | 112 | 69% |
| fedavg 1 uniform | pooled | rich | +99.6 | [+75.4, +123.7] | 680 | 28% |
| fedavg 1 uniform | pooled | all | +97.0 | [+73.0, +121.3] | 792 | 29% |
| fedavg 1 uniform +FT | fedavg 1 +FT | sparse | -9.9 | [-13.6, -6.9] | 112 | 85% |
| fedavg 1 uniform +FT | fedavg 1 +FT | rich | +31.3 | [+23.3, +39.5] | 680 | 22% |
| fedavg 1 uniform +FT | fedavg 1 +FT | all | +30.3 | [+22.6, +38.4] | 792 | 24% |
| fedavg 0.25 +FT | pooled | sparse | -3.3 | [-7.6, +1.7] | 112 | 70% |
| fedavg 0.25 +FT | pooled | rich | +11.6 | [+1.3, +22.6] | 680 | 72% |
| fedavg 0.25 +FT | pooled | all | +11.3 | [+1.1, +21.9] | 792 | 72% |
| fedavg 1 uniform +FT | pooled | sparse | -11.8 | [-17.0, -6.9] | 112 | 73% |
| fedavg 1 uniform +FT | pooled | rich | +40.8 | [+23.7, +58.5] | 680 | 68% |
| fedavg 1 uniform +FT | pooled | all | +39.6 | [+22.8, +57.2] | 792 | 68% |
| fedavg 0.25 +FT | fedavg 0.25 | sparse | -9.0 | [-14.6, -3.0] | 112 | 73% |
| fedavg 0.25 +FT | fedavg 0.25 | rich | -48.8 | [-61.1, -37.1] | 680 | 94% |
| fedavg 0.25 +FT | fedavg 0.25 | all | -47.9 | [-60.2, -36.8] | 792 | 94% |
| fedavg 0.25 | fedavg 1 | sparse | -4.8 | [-6.4, -3.1] | 112 | 89% |
| fedavg 0.25 | fedavg 1 | rich | +1.0 | [-0.1, +2.1] | 680 | 65% |
| fedavg 0.25 | fedavg 1 | all | +0.9 | [-0.2, +1.9] | 792 | 66% |

