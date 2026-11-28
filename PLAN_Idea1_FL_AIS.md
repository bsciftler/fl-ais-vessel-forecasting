# Plan — Idea 1: Does FL help vessels with little local history? (NY Harbor AIS)

## 0. Data source (decided)
- **NOAA MarineCadastre daily AIS**, US-wide, already filtered to 1-minute fixes:
  `https://coast.noaa.gov/htdata/CMSP/AISDataHandler/2023/AIS_2023_MM_DD.zip` (~330 MB/day zipped).
  This is the same archive the AccessAIS web tool serves, but scriptable and reproducible.
- 2024 files are listed in the index but currently return HTTP 404; 2025 is not published. → use **2023**.
- Area: NY Harbor approach box, lat 40.35–41.00, lon −74.35 to −73.55 (Ambrose/Sandy Hook, Lower/Upper Bay,
  Kill Van Kull, Newark Bay entrance, lower Hudson/East River). Filtered on the fly; ~8 MB/day gzipped.
- Columns: MMSI, BaseDateTime (UTC), LAT, LON, SOG, COG, Heading, VesselName, IMO, CallSign, VesselType,
  Status, Length, Width, Draft, Cargo, TransceiverClass.
- Cite as: Bureau of Ocean Energy Management & NOAA Office for Coastal Management, *AIS Vessel Traffic Data*,
  MarineCadastre.gov (accessed 2026-11-27). Data description: https://www.fisheries.noaa.gov/inport/item/70162

```bash
scripts/download_ais_nyh.sh 2023-06-05 2023-06-18 4   # pilot (2 weeks), ~15 min
scripts/download_ais_nyh.sh 2023-06-19 2023-07-30 4   # extend to 8 weeks (~45 min, ~350 MB)
```

## 1. Phase A — Cohort audit (go/no-go, ~1 day)
`scripts/cohort_audit.py` — definitions are fixed at the top of the file *before* looking at results:
- Passage: run of fixes with SOG ≥ 1 kn, gaps ≤ 150 s, ended by ≥ 10 min stopped or a gap; must be ≥ 15 min.
- Window: 10 min history + 5 min horizon, stride 1 min, never crossing a gap or split boundary.
- Splits are chronological; a passage crossing a boundary is discarded.
- Eligible vessel: ≥ 1 train and ≥ 1 test passage. Sparse: 1–3 train passages; rich: ≥ 4.

Pilot (2 weeks, Mon 5 – Sun 18 Jun 2023): train ≤ 13 Jun, val 14–15 Jun, test 16–18 Jun.
```bash
.venv/bin/python scripts/cohort_audit.py data/ais_nyh_2023 --train-end 2023-06-13 --val-end 2023-06-15 --out results/audit_pilot
```
8-week run (5 Jun – 30 Jul): train weeks 1–5 (≤ 9 Jul), val week 6 (≤ 16 Jul), test weeks 7–8.

**Decision rule.** Proceed if, on the 8-week window, roughly ≥ 30 eligible sparse vessels and ≥ 30 rich vessels
remain, across more than one vessel type, and the top-10 vessels hold well under ~70 % of training windows.
If ferries/tugs dominate, reframe as a ferry/tug case study or fall back to Idea 2.

## 2. Phase B — Preprocessing (~3 days)
1. Project lat/lon to local metric coordinates (UTM 18N, EPSG:32618) → displacement targets in metres.
2. Resample each passage to an exact 60 s grid (linear interpolation only inside gaps ≤ 150 s).
3. Inputs per step: Δx, Δy, SOG, sin/cos COG (10 steps). Target: Δx, Δy at +5 min.
4. Normalisation statistics from the **training split only** (global for pooled/FedAvg; also save per-client stats).
5. Tag each test window as straight vs turning (e.g., |ΔCOG| over horizon > 20°).

## 3. Phase C — Models & training (RTX 3090, ~1 week)
Same tiny GRU (e.g., 1 layer, 64 hidden, ~15 k params) for all learned arms.
| Arm | Description |
|---|---|
| CV | Constant speed & course extrapolation (no training) |
| Local | One GRU per vessel on its own train windows, early stopping on its own val |
| Pooled | One GRU on all vessels' train windows (centralised upper reference) |
| FedAvg | Each vessel = client; E local epochs; participation C ∈ {25 %, 50 %, 100 %} |

- Seeds: 5 per configuration.
- Report at fixed rounds **and** at equal cumulative client updates (rounds × C × clients).
- Communication cost: model bytes × participating clients × rounds.
- Framework: plain PyTorch loop (simplest for exact control); Flower optional.

## 4. Phase D — Evaluation
- Primary metric: final displacement error at +5 min (m), per vessel = mean over its test windows.
- Primary analysis: paired difference FedAvg − Local per vessel, **each vessel weighted equally**;
  95 % CI by bootstrapping vessels (10 000 resamples), reported separately for sparse and rich groups.
- Secondary: proportion of sparse vessels improved; comparison with CV (if FedAvg ≤ CV is not shown, the
  operational case is weak); straight vs turning; bytes exchanged vs error curve.

## 5. Paper outline (Seatific)
Intro & gap (vs E-FVTP) → Data & cohort table → Methods → Results (error in metres, sparse vs rich,
participation/communication trade-off) → Limitations (one port, one season, AIS quality) → Conclusion.

## 6. Timeline (indicative)
| Week | Work |
|---|---|
| 1 | Download 8 weeks, run audit, go/no-go |
| 2 | Preprocessing + CV/Local/Pooled baselines |
| 3–4 | FedAvg sweeps, seeds, equal-update analysis |
| 5 | Bootstrap analysis, figures |
| 6–7 | Writing; fuller literature check on E-FVTP and citing papers |
