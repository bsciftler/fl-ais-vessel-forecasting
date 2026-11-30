# Cohort audit (56 days; train <= 2023-09-10, val <= 2023-09-17, test after)

- Passages (>= 15 min underway, gaps <= 150s): 68,434 (+138 discarded for crossing a split boundary)
- Vessels with any passage: 2,882
- **Eligible vessels (>=1 train and >=1 test passage): 794** -> sparse (1-3 train passages): 114, rich: 680

## Per split

| split   |   vessels |   passages |   windows |
|:--------|----------:|-----------:|----------:|
| train   |      2226 |      43857 |   3007971 |
| val     |       999 |       8374 |    581841 |
| test    |      1334 |      16203 |   1172978 |

## Eligible vessels by type and group

| type_group           |   rich |   sparse |
|:---------------------|-------:|---------:|
| cargo                |     21 |       21 |
| dredge/dive/military |      7 |        1 |
| fishing              |      4 |        0 |
| high-speed craft     |      4 |        0 |
| other                |     58 |        8 |
| passenger/ferry      |    158 |        4 |
| sailing/pleasure     |    224 |       66 |
| special craft        |     34 |        2 |
| tanker               |     11 |        4 |
| towing               |    136 |        2 |
| tug                  |     15 |        3 |
| unknown              |      8 |        3 |

## Training-passage count distribution (eligible vessels)

|       |   train passages |
|:------|-----------------:|
| count |            794   |
| mean  |             44   |
| std   |             58.1 |
| min   |              1   |
| 25%   |              6   |
| 50%   |             18   |
| 75%   |             60   |
| max   |            321   |

- Share of training windows held by top-10 vessels: 10% (high share = ferry case study rather than fleet-wide result)
