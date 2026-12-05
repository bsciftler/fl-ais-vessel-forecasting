# Federated learning for 5-minute vessel trajectory forecasting: does it help vessels with little history?

This repository contains the code, configuration and results needed to reproduce the study. It uses NOAA AIS data for New York Harbor, 5 June – 30 July 2023. Each of 969 vessels is a federated client, and a small GRU predicts its displacement 5 minutes ahead. The study compares:
- constant speed/course (CV),
- per-vessel (local) models,
- a pooled central model,
- FedAvg at 25 / 50 / 100 % participation, with and without per-vessel fine-tuning.

| Document | Contents |
|---|---|
| [EXPERIMENT_PROTOCOL.md](EXPERIMENT_PROTOCOL.md) | the pre-specified protocol, its dated amendments and a disclosure |
| [DECISION_LOG.md](DECISION_LOG.md) | every design, tuning and analysis decision: when, why, and what had been seen at the time |
| [results/fl_summary.md](results/fl_summary.md) | pre-specified results (the paper's main tables) |
| [results/posthoc.md](results/posthoc.md) | post-hoc analyses, labelled as such |
| `runs_final/` | per-vessel test results of every run (re-analyse without retraining) |

## Quick start (Linux, ideally with an NVIDIA GPU)

```bash
git clone <repository-url> fl-ais && cd fl-ais        # or download and unzip the archive
./reproduce.sh                                        # the whole study, about 2.5 h on 4x NVIDIA L4
```

The script does everything:
1. installs the system tools and a Python environment with the exact package versions;
2. downloads the AIS data;
3. rebuilds the dataset and checks it against the original hash;
4. runs the correctness tests;
5. trains all arms with 5 seeds;
6. writes the analyses to `results/repro/nyh_2023/`;
7. compares the new numbers with the original results (`comparison.md`, verdict at the top).

**If it is interrupted, run the same command again.** Downloaded days, built datasets and finished runs are skipped.

| Want to… | Command |
|---|---|
| Re-analyse the original runs only (minutes, no GPU) | `RUNS=runs_final STAGES="setup analyze compare" ./reproduce.sh`. The post-hoc analysis also needs `work/nyh_2023/vessels.csv`, so run `STAGES="download preprocess"` first and then add `posthoc` |
| Repeat hyper-parameter tuning too (+ about 2 h) | set `TUNING=full` in the config |
| Use fewer GPUs | `NGPU=2 ./reproduce.sh` |
| Run only some stages | `STAGES="train analyze compare" ./reproduce.sh` |

The stages, in order, are: `setup download audit preprocess verify test tune train analyze posthoc prereg figures compare provenance`.

## Running a new study (other port, period or definitions)

1. `cp config/nyh_2023.env config/my_study.env` and edit it: box, dates, split days, output folders, seeds, tuning. Leave `REF_*` empty.
   - **Use a new `AIS_DIR` if you change the box**, because daily files that already exist are reused.
2. Use `TUNING=full` for a new dataset. The frozen hyper-parameters were tuned for NY Harbor.
3. `./reproduce.sh config/my_study.env`

Where the other settings live:

| Setting | Location |
|---|---|
| Model and training defaults | command-line defaults of `scripts/train_fl.py` |
| Tuning grids | `scripts/tune*.sh` |
| Arms and seeds | `scripts/run_all.sh` |
| Definitions (passage, window, sparse threshold, turning) | constants at the top of `scripts/cohort_audit.py` and `scripts/preprocess.py` |

Good practice, as followed in this study:
- record every change in `DECISION_LOG.md` before running;
- tune on validation only;
- don't look at test results until the configuration is frozen.

## What gets produced

| File | Contents |
|---|---|
| `results/repro/<study>/audit/summary.md` | cohort: passages, eligible vessels, sparse/rich, vessel types |
| `results/repro/<study>/fl_summary.md` | pre-specified analysis: errors by arm, paired vessel-bootstrap CIs vs Local and CV, sensitivity, by vessel type; fixed-round and equal-update selection |
| `results/repro/<study>/posthoc.md` | P1 window-weighted metric, P2 vessel-type split, P3 vessels with and without validation windows, P4 direct contrasts |
| `results/repro/<study>/comparison.md` | the reproduction compared number by number with `results/fl_summary.md` |
| `results/repro/<study>/provenance/` | hashes of data and code, package versions, hardware, git commit |

## Requirements and expected run times

| Item | Requirement |
|---|---|
| Operating system | Linux x86_64 (tested on Ubuntu 24.04 on Google Cloud) |
| Tools | `bash`, `curl`, `bsdtar` (`libarchive-tools`), Python 3 with `venv`. The setup stage installs the missing tools with `apt-get` when available. |
| Python packages | exact versions in `requirements-lock.txt` (torch 2.15.0, CUDA 13). `LOCKED=0` uses the looser `requirements.txt`. |
| Hardware | original run: 4× NVIDIA L4 (24 GB). One GPU works but takes about 4 times longer. CPU-only works but takes days. |
| Disk | about 2 GB (filtered AIS about 0.4 GB, dataset about 0.9 GB) |

| Stage | Time on 4× L4 |
|---|---|
| Download (16 parallel) | about 20–40 min |
| Preprocessing | about 5 min |
| Final runs (31 jobs) | about 1 h 50 min |
| Tuning (only with `TUNING=full`) | about 2 h |

## How exact is the reproduction?

- **Data.** The dataset is deterministic. `verify` checks the SHA-256 of `windows.npz` and `vessels.csv` against the original run. A mismatch means NOAA re-issued a file or different package versions were used.
- **Training.** GPU training is not bit-for-bit deterministic, so the 5-seed means may move by about 1–3 m; `compare` flags differences above 5 m.
- **What should not change:** all conclusions, including every CI's position relative to 0 for the primary contrasts.

## Data

NOAA Office for Coastal Management / BOEM, *MarineCadastre.gov AIS data* (U.S. Government work, public domain): `https://coast.noaa.gov/htdata/CMSP/AISDataHandler/<year>/AIS_<yyyy>_<mm>_<dd>.zip`.

Raw national files are streamed and filtered to the study box. They are never stored.

## Repository layout

```
reproduce.sh               one-command pipeline (stages above)
config/                    study configuration and frozen hyper-parameters
scripts/                   download, audit, preprocess, model and training (fl_core.py, train_fl.py),
                           tuning, final runs, analysis, post-hoc, comparison, tests
results/                   original results and provenance (reference for comparison)
runs_final/                original per-vessel results of all 31 final runs
EXPERIMENT_PROTOCOL.md     pre-specified protocol and amendments
DECISION_LOG.md            audit trail of decisions
archive/vm_bundles/        historical install bundles used during the study (not needed to reproduce)
```

## Citation and licence
- **Citation:** see [CITATION.cff](CITATION.cff). Archive DOI: [10.5281/zenodo.24865501](https://doi.org/10.5281/zenodo.24865501) (v1.0.0). The journal article citation will be added on publication.
- **Licences:**
  - code under MIT ([LICENSE](LICENSE));
  - results and documents under CC BY 4.0;
  - AIS source data is a public-domain U.S. Government work.

  Details are in [LICENSE-results.md](LICENSE-results.md).
- **Run logs:** in the logs under `runs_final/logs/`, the home folder of the original VM is shortened to `~/`.
