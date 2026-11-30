# Cohort audit (56 days; train <= 2023-07-09, val <= 2023-07-16, test after)

- Passages (>= 15 min underway, gaps <= 150s): 70,044 (+160 discarded for crossing a split boundary)
- Vessels with any passage: 3,063
- **Eligible vessels (>=1 train and >=1 test passage): 969** -> sparse (1-3 train passages): 192, rich: 777

## Per split

| split   |   vessels |   passages |   windows |
|:--------|----------:|-----------:|----------:|
| train   |      2444 |      44056 |   3032754 |
| val     |       983 |       8253 |    596202 |
| test    |      1468 |      17735 |   1264279 |

## Eligible vessels by type and group

| type_group           |   rich |   sparse |
|:---------------------|-------:|---------:|
| cargo                |     19 |       19 |
| dredge/dive/military |      4 |        0 |
| fishing              |      9 |        4 |
| high-speed craft     |      4 |        0 |
| other                |     64 |       11 |
| passenger/ferry      |    170 |        8 |
| sailing/pleasure     |    308 |      130 |
| special craft        |     34 |        1 |
| tanker               |     11 |        5 |
| towing               |    130 |        8 |
| tug                  |     16 |        3 |
| unknown              |      8 |        3 |

## Training-passage count distribution (eligible vessels)

|       |   train passages |
|:------|-----------------:|
| count |            969   |
| mean  |             37   |
| std   |             55.8 |
| min   |              1   |
| 25%   |              4   |
| 50%   |             12   |
| 75%   |             46   |
| max   |            346   |

- Share of training windows held by top-10 vessels: 9% (high share = ferry case study rather than fleet-wide result)
