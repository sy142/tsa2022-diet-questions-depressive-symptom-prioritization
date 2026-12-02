# Changelog

## v1.3.0 — 2026-12-02

Fold composition and two sensitivity analyses requested during peer review, added after the primary analysis was complete; all outputs of versions 1.0.0, 1.1.0 and 1.2.0 are unchanged. The new outputs are in `Results/Rev1/`, and their numbers are in `Results/sayilar.json` under `rev1/ae` (`Codes/rev1_ae.R`).

- Composition of the ten household-blocked folds of the primary assignment: adults, households, PHQ-8-positive adults, weighted population share and weighted prevalence (Table R1-T7; Table S18 of the article).
- Fold-specific preprocessing (Table R1-T8; Table S19):
  - the income-group boundaries (weighted band shares closest to 20%, 40%, 60% and 80%) and the day-count prior scales (the form selected in the primary analysis, with the training-fold SD) were computed in each training fold of the primary assignment and applied to its evaluation fold;
  - M0, M1 and M2 were refitted in every fold with the primary seeds, priors and iterations;
  - the primary selection rule and the paired household bootstrap replicates (2000) were used.
- Adults without self-reported depression in the previous 12 months (Table R1-T8; Table S19): M0 and M1 refitted in the primary folds restricted to the 12,058 eligible adults who did not report depression, with the same selection rule and bootstrap replicates.

## v1.2.0 — 2026-12-01

Temporal validation in the 2025 wave and household bootstrap with refitting. Both analyses were requested during peer review and added after the primary analysis was complete; all outputs of versions 1.0.0 and 1.1.0 are unchanged. The new outputs are in `Results/Rev1/`, and their numbers are in `Results/sayilar.json` under `rev1/ra` and `rev1/rb`.

- Household bootstrap with refitting (Table R1-T6; Table S16 of the article; `Codes/rev1_ra.R`). In every replicate:
  - households were resampled with replacement, and all copies of a household were placed in the same fold;
  - ten household-blocked folds were rebuilt;
  - M0 and M1 were refitted in every fold with the submitted priors and selection rule (1000 warm-up and 1500 sampling iterations, 4 chains).
  - The number of replicates was fixed by a timing rule before any replicate difference was viewed (`Codes/ra_B_kur.py`).
  - Replicates that did not converge after one refit were counted and not replaced.
  - One row per replicate in `Results/Rev1/ra_tekrarlar.csv`.
- Temporal validation in the 2025 wave of the Türkiye Health Survey (Table R1-T5; Table S17; `Codes/rev1_rb.R`):
  - M0, M1, M1F and M1V, fitted once to the 2022 analysis sample, were applied to the 2025 eligible adults without refitting or recalibration.
  - The variable mapping (`Results/Rev1/rb_esleme_tablosu.csv`, in Turkish) was locked before any performance measure was computed, together with the eligible sample, the weighted prevalence and the predictor distributions.
  - Invitations follow the weighted quantile in the full 2025 sample (no folds).
  - 95% CIs come from a household bootstrap of the 2025 sample (2000 replicates) with the models held fixed.
  - The 2025 microdata are not included.
- Both waves are cross-sectional; the temporal validation asks whether the ranking holds in another year, not whether it predicts the later onset of depression.

## v1.1.0 — 2026-11-30

Additional analyses for peer review, added after the primary analysis was complete. All outputs of v1.0.0 are unchanged; the new outputs are in `Results/Rev1/` and `Figures/Rev1/`, and their numbers are in `Results/sayilar.json` under `rev1`.

- New models, fitted with the priors, iterations, convergence criteria and first fold assignment of the primary analysis and evaluated on the same paired household bootstrap replicates (2000): M1F (M0 plus the fruit question), M1V (M0 plus the vegetable or salad question) and MAS (M0 plus the physical activity and social support questions, without the diet questions). Contrasts at 10%, 20% and 30% capacity and differences in weighted AUC (Table R1-T1; Table S12 of the article).
- Adults whose invitation status changes when the two diet questions are added to M0 at 20% capacity, with maximal-overlap pairing of fractional inclusions and the M0 rank position (Table R1-T2; Table S13).
- Detection yield for an outcome that excludes the two PHQ-2 items (PHQ-6 ≥ 8, an exploratory threshold), with the models and rankings unchanged (Table R1-T3; Table S14).
- Household income equivalized with the modified OECD scale, with members of unknown age weighted 0.5 or 0.3; M0 and M1 refitted with the primary folds, priors and seeds (Table R1-T4; Table S15).
- Figures 2, 3 and S4 redrawn for readability (larger text, model markers, higher contrast of intervals and reference lines; data and colors unchanged). Figures 1 and S3 redrawn with the number style only (1000 instead of 1,000).
- A verification step reruns the v1.0.0 analysis from the raw microdata with the cached posterior draws and compares every field of `Results/sayilar.json` with v1.0.0 (`Results/Rev1/kapi/`): 2347 fields, 1667 bit-identical and 680 differing in the last bits (largest difference 1.1 × 10⁻¹²).
- Cells based on fewer than 20 unweighted observations are merged with an adjacent category or not shown.
- Intervals are conditional on the fitted models and fold assignments; no adjustment was made for multiple comparisons.

## v1.0.0 — 2026-11-01

First public release of the analysis code and aggregated outputs.

- Prespecified analysis (analysis plan of 31 October 2026, `docs/analysis_plan_TR.md`, in Turkish), written before any model was fitted:
  - Bayesian logistic models M0, M1 and M2 (brms with CmdStan).
  - Household-blocked 10-fold cross-validation with five fold assignments (the first primary).
  - Capacity-constrained selection within folds at the weighted (1 − c) quantile with fractional inclusion of the boundary group.
  - Paired household cluster bootstrap (2,000 replicates).
  - Equal selection proportion across income groups, subgroup capture, sensitivity analyses A–G, discrimination and calibration.
- Decisions taken by rules stated before fitting: day-count prior scale chosen by the prior predictive check (Table S3, Figure S1); cross-validation draws increased from 1,500 to 6,000 per chain under the Monte Carlo error rule (`Results/log/_ilk_kosu_s1500/`).
- Descriptive additions made after the main results were seen:
  - Bootstrap medians in all summaries.
  - Capacity window H (fine grid 0.08–0.32, step 0.005).
  - Table S8 extended to 10% and 30% capacity for the five fold assignments.
  - The upper bound of detection yield under within-fold selection (`Results/denetim/kat_duzeyi_tavan.csv`; Figure 2a).
  - 1,000 posterior draws of each full-data model (`Results/model_cekilisleri/`) with a scoring function (`Codes/skorla.R`) that reproduces the model predictions.
- A clean run from the raw microdata with empty caches (1 November 2026; `Results/log/kosu_temiz.txt`) reproduced every number of the previous run exactly on the same software and hardware. The additions listed above were computed afterwards from the same cached model fits (the design matrix and model inputs are unchanged), and every earlier field of `Results/sayilar.json` stayed identical.
