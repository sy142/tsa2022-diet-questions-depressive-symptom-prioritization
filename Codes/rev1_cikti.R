r1_klasor <- rev1_dizin$sonuc
r1_kosullu <- "Conditional on fitted models and folds"
r1_tablo_listesi <- character(0)

r1_tablo_baslat <- function() {
  wb <<- createWorkbook()
  invisible(TRUE)
}

r1_tablo <- function(disp, ad, baslik, ...) {
  tablo_cikar(disp, ad, baslik, klasor = r1_klasor, ...)
  r1_tablo_listesi <<- c(r1_tablo_listesi, ad)
  invisible(ad)
}

r1_tablo_bitir <- function() {
  if (!length(names(wb))) return(invisible(FALSE))
  hedef <- file.path(r1_klasor, "tablolar_tumu_rev1.xlsx")
  saveWorkbook(wb, hedef, overwrite = TRUE)
  system2(rev1_python(), c("-I", shQuote(normalizePath("Codes/xlsx_simge.py")), shQuote(normalizePath(hedef))))
  invisible(TRUE)
}

r1_ga <- function(x, d = 2) if (is.null(x) || !nrow(x)) "–" else bicim_ga(x$tahmin, x$alt, x$ust, d)
r1_sec <- function(tab, k, cc = NULL) {
  x <- tab[karsilastirma == k]
  if (!is.null(cc) && "c" %in% names(x)) x <- x[abs(c - cc) < 1e-9]
  x
}

r1_pozitif <- "PHQ-8-positive"
r1_karsitlik_et <- c("M1F − M0" = "Fruit question alone (M1F − M0)", "M1V − M0" = "Vegetable or salad question alone (M1V − M0)",
                     "M1 − M1V" = "Fruit question added to the vegetable or salad question (M1 − M1V)", "M1 − M1F" = "Vegetable or salad question added to the fruit question (M1 − M1F)",
                     "M1 − M0" = "Both diet questions (M1 − M0; primary contrast)", "MAS − M0" = "Physical activity and social support questions without diet (MAS − M0)",
                     "M2 − MAS" = "Both diet questions added to the physical activity and social support questions (M2 − MAS)")
r1_t1_bloklar <- list(list(baslik = NULL, k = "M1 − M0"),
                      list(baslik = "Diet questions over M0", k = c("M1F − M0", "M1V − M0", "M1 − M1V", "M1 − M1F")),
                      list(baslik = "Physical activity and social support questions", k = c("MAS − M0", "M2 − MAS")))

t_r1_t4 <- function(rc, ml) {
  fk <- rbind(rc$fark[, .(karsilastirma, c, tahmin, alt, ust)], ml$fark[, .(karsilastirma, c, tahmin, alt, ust)])
  af <- rbind(rc$auc_fark[, .(karsilastirma, tahmin, alt, ust)], ml$auc_fark[, .(karsilastirma, tahmin, alt, ust)])
  satir <- function(k) data.table(a = r1_karsitlik_et[[k]], b = r1_ga(r1_sec(fk, k, 0.10)), c = r1_ga(r1_sec(fk, k, 0.20)), d = r1_ga(r1_sec(fk, k, 0.30)), e = r1_ga(af[karsilastirma == k], 3))
  parcalar <- list()
  grup_i <- integer(0)
  for (bl in r1_t1_bloklar) {
    if (!is.null(bl$baslik)) {
      parcalar[[length(parcalar) + 1]] <- data.table(a = bl$baslik, b = "", c = "", d = "", e = "")
      grup_i <- c(grup_i, sum(vapply(parcalar, nrow, 0L)))
    }
    parcalar[[length(parcalar) + 1]] <- rbindlist(lapply(bl$k, satir))
  }
  disp <- rbindlist(parcalar)
  girinti <- setdiff(seq_len(nrow(disp))[-1], grup_i)
  bes_atama <- duyarlilik[kod == "A_aralik" & karsilastirma == "M1 − M0" & abs(c - 0.20) < 1e-9]
  setnames(disp, c("Contrast", "10% capacity", "20% capacity", "30% capacity", "Difference in weighted AUC (95% CI)"))
  r1_tablo(disp, "TableR1-T1_beslenme_yasam_tarzi", "Table R1-T1. Differences in detection yield and weighted AUC between models with and without the fruit, vegetable or salad, and physical activity and social support questions.",
           ust = list(degerler = c("Contrast", "Difference in detection yield per 1000 eligible adults (95% CI)", "Difference in weighted AUC (95% CI)"), genislik = c(1, 3, 1), dikey = c(1L, 5L)),
           grup_satir = grup_i, girinti = girinti, yatay = TRUE,
           notlar = sprintf("M0, routine characteristics (sociodemographic and chronic-condition predictors); M1F and M1V, M0 plus the fruit or the vegetable or salad frequency question; M1, M0 plus both; MAS, M0 plus the physical activity and social support questions of M2; M2, M1 plus the same questions. Detection yield, selected %s adults per 1000 eligible adults; at 10%%, 20%% and 30%% capacity, 100, 200 and 300 of 1000 eligible adults are invited. First fold assignment only (primary contrast at 20%% capacity across five assignments, %s); contrasts added after the primary analysis, without multiplicity adjustment. 95%% CI, paired household bootstrap (%s replicates), conditional on fitted models and folds. AUC, area under the receiver operating characteristic curve.",
                            r1_pozitif, bicim_aralik(bes_atama$alt, bes_atama$ust, 2), bicim_n(B_boot)))
}

t_r1_t5 <- function(sg) {
  g <- rbind(sg$tum, sg$grup, fill = TRUE)
  sutun <- c("tum", "ikisi", "yalniz_M0", "yalniz_M1", "hicbiri")
  bos <- function(et) as.data.table(c(list(a = et), as.list(setNames(rep("", length(sutun)), sutun))))
  satir <- function(et, f) as.data.table(c(list(a = et), as.list(setNames(vapply(sutun, function(k) f(g[grup == k]), ""), sutun))))
  A <- rbind(
    satir("Adults per 1000 eligible adults", function(x) bicim_sayi(x$per1000, 1)),
    satir("Unweighted effective n", function(x) bicim_n(round(x$n_etkin))),
    satir(sprintf("%s adults per 1000 eligible adults", r1_pozitif), function(x) if (x$n_pozitif_etkin < 20) "–" else bicim_sayi(x$pozitif_per1000, 1)),
    satir(sprintf("%s share of the group, %%", r1_pozitif), function(x) if (x$n_pozitif_etkin < 20) "–" else bicim_yuzde(x$pozitif_pay, 1)))
  kat_et <- etk$kategori$siklik
  birlesik <- unique(sg$kategori[gosterim == "birlesik", .(birlesik_duzeyler)])
  birlesik[, harf := letters[seq_len(.N)]]
  birlesik[, etiket := vapply(strsplit(birlesik_duzeyler, "+", fixed = TRUE), function(dz) {
    if (dz[1] == siklik_kodlari[1]) sprintf("%s or more often", kat_et[[dz[length(dz)]]])
    else if (dz[length(dz)] == siklik_kodlari[length(siklik_kodlari)]) sprintf("%s or less often", kat_et[[dz[1]]])
    else paste(unlist(kat_et[dz]), collapse = " or ")
  }, "")]
  blok_kat <- function(v) {
    x <- sg$kategori[degisken == v]
    rbindlist(lapply(siklik_kodlari, function(dz) {
      h <- function(gr) {
        if (!gr %in% x$grup) return("")
        r <- x[grup == gr & duzey == dz]
        switch(r$gosterim, sifir = bicim_sayi(0, 1), birlesik_alt = "–", deger = bicim_sayi(r$yuzde, 1),
               birlesik = sprintf("%s^{%s}", bicim_sayi(r$yuzde, 1), birlesik[birlesik_duzeyler == r$birlesik_duzeyler, harf]))
      }
      as.data.table(c(list(a = kat_et[[dz]]), as.list(setNames(vapply(sutun, h, ""), sutun))))
    }))
  }
  s <- sg$sira
  sira_satir <- function(et, k) {
    z <- bos(et)
    z$yalniz_M0 <- bicim_sayi(s[grup == "yalniz_M0", get(k)], 1)
    z$yalniz_M1 <- bicim_sayi(s[grup == "yalniz_M1", get(k)], 1)
    z
  }
  disp <- rbind(A, bos("Fruit frequency, % of group"), blok_kat("meyve"), bos("Vegetable or salad frequency, % of group"), blok_kat("sebze"),
                bos("M0 rank position (weighted % of the fold ranked at or above)"), sira_satir("10th percentile", "q10"), sira_satir("25th percentile", "q25"), sira_satir("Median", "q50"),
                sira_satir("75th percentile", "q75"), sira_satir("90th percentile", "q90"))
  grup_i <- which(apply(as.matrix(disp[, sutun, with = FALSE]), 1, function(r) all(r == "")))
  setnames(disp, c("Characteristic", "All eligible adults", "Invited by M0 and M1", "Invited by M0 only (displaced when the diet questions are added)", "Invited by M1 only (added)", "Invited by neither"))
  d0 <- g[grup == "yalniz_M0", pozitif_per1000]
  d1 <- g[grup == "yalniz_M1", pozitif_per1000]
  birlesik_not <- if (nrow(birlesik)) paste(sprintf("^{%s} %s; categories with fewer than 20 observations merged.", birlesik$harf, birlesik$etiket), collapse = " ") else ""
  notlar <- paste0(
    "Selection within each fold of the first fold assignment at 20% capacity (200 of 1000 eligible adults invited), as in the primary analysis; fractional inclusions at the boundary were paired by maximal overlap (Methods).",
    if (sg$kesirli$ikisinde == 0) " No adult was included fractionally by both models." else "",
    " Effective n, sum of inclusion fractions. Rank position, weighted share of the fold with an M0 score at least as high as the adult's own. Percentages are weighted. ",
    sprintf("The %s rows of the two middle columns differ by the difference in detection yield at 20%% capacity (%s − %s per 1000). –, not shown (fewer than 20 observations). ", r1_pozitif, bicim_sayi(d1, 1), bicim_sayi(d0, 1)),
    birlesik_not)
  r1_tablo(disp, "TableR1-T2_sinir_gecisi", "Table R1-T2. Adults whose invitation status changes when the two diet questions are added (M1 compared with M0) at 20% capacity.",
           grup_satir = grup_i, girinti = setdiff(seq_len(nrow(disp)), c(grup_i, seq_len(nrow(A)))), yatay = TRUE, notlar = trimws(notlar))
}

t_r1_t6 <- function(rd) {
  st_et <- c(M0 = "M0", M1 = "M1", M2 = "M2", PHQ2 = "PHQ-2 ranking", rastgele = "Random selection", ideal = "Perfect ranking (upper bound)")
  p8 <- say$p
  p6 <- rd$p6
  duy <- function(D, p) bicim_sayi(D / (10 * p), 1)
  satirlar <- list()
  grup_i <- integer(0)
  for (cc in kap3) {
    satirlar[[length(satirlar) + 1]] <- data.table(a = sprintf("Capacity %d%% (%d of 1000 eligible adults invited)", round(100 * cc), round(1000 * cc)), b = "", b2 = "", c = "", c2 = "")
    grup_i <- c(grup_i, sum(vapply(satirlar, nrow, 0L)))
    for (st in names(st_et)) {
      e8 <- egri_oz[strateji == st & abs(c - cc) < 1e-9 & olcu == "D"]
      e6 <- rd$D[strateji == st & abs(c - cc) < 1e-9]
      satirlar[[length(satirlar) + 1]] <- data.table(a = st_et[[st]], b = r1_ga(e8, 1), b2 = duy(e8$tahmin, p8), c = r1_ga(e6, 1), c2 = duy(e6$tahmin, p6))
    }
    for (k in c("M1 − M0", "PHQ2 − M1")) {
      f8 <- rd$fark_phq8[karsilastirma == k & abs(c - cc) < 1e-9]
      f6 <- r1_sec(rd$fark, k, cc)
      satirlar[[length(satirlar) + 1]] <- data.table(a = sub("PHQ2", "PHQ-2", k), b = r1_ga(f8, 2), b2 = duy(f8$tahmin, p8), c = r1_ga(f6, 2), c2 = duy(f6$tahmin, p6))
    }
  }
  satirlar[[length(satirlar) + 1]] <- data.table(a = "Discrimination, weighted AUC (95% CI)", b = "", b2 = "", c = "", c2 = "")
  grup_i <- c(grup_i, sum(vapply(satirlar, nrow, 0L)))
  for (m in c("M0", "M1", "M2", "PHQ2")) {
    satirlar[[length(satirlar) + 1]] <- data.table(a = st_et[[m]], b = r1_ga(performans[model == m & olcu == "AUC"], 3), b2 = "", c = r1_ga(rd$auc[model == m], 3), c2 = "")
  }
  satirlar[[length(satirlar) + 1]] <- data.table(a = "M1 − M0", b = r1_ga(performans[model == "M1 − M0" & olcu == "AUC"], 3), b2 = "", c = r1_ga(rd$auc_fark[karsilastirma == "M1 − M0"], 3), c2 = "")
  disp <- rbindlist(satirlar)
  setnames(disp, c("Strategy", "Detection yield (95% CI)", "Sensitivity, %", "Detection yield (95% CI) ", "Sensitivity, % "))
  r1_tablo(disp, "TableR1-T3_phq6", "Table R1-T3. Detection yield and discrimination for the primary outcome (PHQ-8 ≥ 10) and for an outcome that excludes the two PHQ-2 items (PHQ-6 ≥ 8).",
           ust = list(degerler = c("Strategy", "PHQ-8 ≥ 10 (primary outcome)", "PHQ-6 ≥ 8 (exploratory threshold)"), genislik = c(1, 2, 2), dikey = 1L),
           grup_satir = grup_i, girinti = setdiff(seq_len(nrow(disp)), grup_i), yatay = TRUE,
           notlar = sprintf("PHQ-6, items 3–8 of the PHQ-8; the cutoff of 8 is the PHQ-8 threshold of 10 rescaled to six items and rounded up, with no validation for the PHQ-6. The PHQ-6 column is used to examine the item overlap; differences between the columns also reflect the change in outcome definition, cutoff and prevalence (weighted prevalence: PHQ-8 ≥ 10, %s%%; PHQ-6 ≥ 8, %s%%). Models were trained for PHQ-8 ≥ 10 and not refitted. Detection yield, selected outcome-positive adults per 1000 eligible adults; sensitivity, detection yield divided by 1000 × prevalence (difference rows, percentage points). 95%% CI, paired household bootstrap (%s replicates), conditional on fitted models and folds. Weighted Pearson correlation of the PHQ-2 total with the PHQ-8 total (part–whole), %s; with the PHQ-6 total, %s.",
                            bicim_sayi(100 * p8, 2), bicim_sayi(100 * p6, 2), bicim_n(B_boot), bicim_sayi(rd$kor$agirlikli_pearson[1], 2), bicim_sayi(rd$kor$agirlikli_pearson[2], 2)))
}

t_r1_t7 <- function(re) {
  k <- re$etkilenen$kisi
  et <- c("tam" = "No missing member record detected", "a" = "(a) Number of missing members known, ages unknown", "a, hane tipi kayıtsız" = "Of which: household type not recorded",
          "b" = "(b) Only the minimum size implied by the household type known", "eksik fert kaydı (a + b)" = "Any missing household member record (a + b)")
  A <- rbindlist(lapply(names(et), function(dz) {
    r <- k[durum == dz]
    if (!nrow(r)) return(data.table(a = et[[dz]], b = "0", c = "0.0", d = "0.0", e = ""))
    data.table(a = et[[dz]], b = if (r$n < 20) "–" else bicim_n(r$n), c = if (r$n < 20) "–" else bicim_sayi(r$yuzde_agirliksiz, 1), d = if (r$n < 20) "–" else bicim_sayi(r$agirlikli_yuzde, 1), e = "")
  }))
  bas <- function(t) data.table(a = t, b = "", c = "", d = "", e = "")
  d_blok <- function(baslik, D, fark) rbind(bas(baslik),
                                           data.table(a = c("M0", "M1", "M1 − M0"), b = "", c = "", d = "",
                                                      e = c(r1_ga(D[strateji == "M0" & abs(c - 0.20) < 1e-9], 2), r1_ga(D[strateji == "M1" & abs(c - 0.20) < 1e-9], 2), r1_ga(fark[abs(c - 0.20) < 1e-9], 2))))
  gond_D <- egri_oz[strateji %in% c("M0", "M1") & olcu == "D", .(strateji, c, tahmin, alt, ust)]
  gond <- fark_oz[karsilastirma == "M1 − M0" & olcu == "fark"]
  B <- rbind(bas("Detection yield at 20% capacity (200 of 1000 eligible adults invited), per 1000 eligible adults"),
             d_blok("Household income group (primary analysis)", gond_D, gond),
             rbindlist(lapply(names(re$senaryolar), function(sn) {
               s <- re$senaryolar[[sn]]
               d_blok(sprintf("Equivalized income fifths, members of unknown age weighted %s", sn), s$D, s$fark)
             })))
  C <- rbind(bas("Agreement of equivalized fifths with the primary household income group"),
             rbindlist(lapply(names(re$senaryolar), function(sn) {
               s <- re$senaryolar[[sn]]
               data.table(a = sprintf(c("Same fifth, members of unknown age weighted %s", "Same or adjacent fifth, members of unknown age weighted %s"), sn), b = "", c = "",
                          d = c(bicim_yuzde(s$ayni, 1), bicim_yuzde(s$ayni_komsu, 1)), e = "")
             })))
  disp <- rbind(bas("Eligible adults by household member record"), A, B, C)
  grup_i <- which(disp$b == "" & disp$c == "" & disp$d == "" & disp$e == "")
  setnames(disp, c("Characteristic", "n", "Unweighted %", "Weighted %", "Estimate (95% CI)"))
  ub <- re$ust_bant
  kesim_cumlesi <- if (all(vapply(re$senaryolar, function(s) abs(s$kesim[4] - ub$deger / 3) < 1e-9, NA)))
    sprintf("the open top income band (%s%% of eligible adults, weighted) was valued at 1.5 × its lower limit, and this value divided by 3.0 forms the 80th percentile cut", bicim_sayi(ub$agirlikli_yuzde, 1)) else
    sprintf("the open top income band (%s%% of eligible adults, weighted) was valued at 1.5 × its lower limit", bicim_sayi(ub$agirlikli_yuzde, 1))
  r1_tablo(disp, "TableR1-T4_esdeger_gelir", "Table R1-T4. Household member records and age-composition sensitivity of the primary contrast to income equivalization.",
           grup_satir = grup_i, girinti = setdiff(seq_len(nrow(disp)), grup_i), yatay = TRUE,
           notlar = sprintf("(a) Gaps in member numbers, or a spouse, mother or father recorded but absent from the microdata; (b) the household type implies more members than recorded. Equivalized income fifths (Methods): %s. M0 and M1 refitted with the primary folds, priors and seeds. 95%% CI, paired household bootstrap (%s replicates), conditional on fitted models and folds. The two scenarios bracket a household's equivalized income only in case (a), provided that the number of missing members is complete; neither estimate bounds the true difference.",
                            kesim_cumlesi, bicim_n(B_boot)))
}

t_r1_t8 <- function(rb, rc) {
  kol <- c("rastgele", "M0", "M1", "M1F", "M1V")
  ga <- function(x, d) if (is.null(x) || !nrow(x)) "–" else bicim_ga(x$tahmin, x$alt, x$ust, d)
  bas <- function(et) as.data.table(c(list(a = et), setNames(as.list(rep("", length(kol))), kol)))
  satir <- function(et, f) as.data.table(c(list(a = et), setNames(lapply(kol, f), kol)))
  ka <- function(x, cc) x[abs(c - cc) < 1e-9]
  D25 <- function(m) ga(ka(rb$egri[strateji == m & olcu == "D"], 0.20), 1)
  D22 <- function(m) ga(if (m == "rastgele") ka(egri_oz[strateji == "rastgele" & olcu == "D"], 0.20) else ka(rc$egri[strateji == m], 0.20), 1)
  F25 <- function(cc) function(m) if (m == "M0") "–" else ga(ka(rb$fark[karsilastirma == paste(m, "− M0") & olcu == "fark"], cc), 2)
  F22 <- function(cc) function(m) if (m == "M0") "–" else ga(if (m == "rastgele") ka(fark_oz[karsilastirma == "rastgele − M0" & olcu == "fark"], cc) else ka(rc$fark[karsilastirma == paste(m, "− M0")], cc), 2)
  A25 <- function(m) if (m == "rastgele") "–" else ga(rb$auc[model == m], 3)
  A22 <- function(m) if (m == "rastgele") "–" else ga(rc$auc[model == m], 3)
  dA25 <- function(m) if (m %in% c("M0", "rastgele")) "–" else ga(rb$auc_fark[karsilastirma == paste(m, "− M0")], 3)
  dA22 <- function(m) if (m %in% c("M0", "rastgele")) "–" else ga(rc$auc_fark[karsilastirma == paste(m, "− M0")], 3)
  K25 <- function(o) function(m) if (m == "rastgele") "–" else ga(rb$kal[model == m & olcu == o], 2)
  K22 <- function(o) function(m) if (!m %in% c("M0", "M1")) "–" else ga(performans[model == m & olcu == o], 2)
  parca <- list(bas("Detection yield per 1000 eligible adults at 20% capacity (95% CI)"), satir("2025 wave", D25), satir("2022 wave", D22),
                bas("Difference from M0 in detection yield per 1000 eligible adults (95% CI)"),
                satir("10% capacity, 2025", F25(0.10)), satir("10% capacity, 2022", F22(0.10)), satir("20% capacity, 2025", F25(0.20)), satir("20% capacity, 2022", F22(0.20)),
                satir("30% capacity, 2025", F25(0.30)), satir("30% capacity, 2022", F22(0.30)),
                bas("Weighted AUC (95% CI)"), satir("2025 wave", A25), satir("2022 wave", A22),
                bas("Difference from M0 in weighted AUC (95% CI)"), satir("2025 wave", dA25), satir("2022 wave", dA22),
                bas("Calibration (95% CI)"), satir("Slope, 2025", K25("egim")), satir("Slope, 2022", K22("egim")), satir("Intercept, 2025", K25("kesisim")),
                satir("Intercept, 2022", K22("kesisim")), satir("Observed/expected ratio, 2025", K25("oe")), satir("Observed/expected ratio, 2022", K22("oe")))
  disp <- rbindlist(parca)
  grup_i <- which(disp$M0 == "" & disp$M1 == "")
  setnames(disp, c("Measure", "Random selection", "M0", "M1", "M1F", "M1V"))
  not_metni <- paste0(
    "Temporal validation: M0, M1, M1F and M1V were fitted once to the 2022 analysis sample (n = %s in %s households; weighted prevalence of a PHQ-8 score ≥ 10, %s%%) ",
    "and applied unchanged to the eligible adults of the 2025 wave (n = %s in %s households; %s%%), without refitting or recalibration; invitations in 2025 follow the weighted quantile ",
    "of the predicted probability in the full sample (no folds), with fractional inclusion at tied scores. Mapping: eligibility, the PHQ-8 items and scoring, the two diet questions and ",
    "the 20 chronic conditions as in 2022; income groups rebuilt on the 2025 weighted distribution with the 2022 rule; education codes mapped to the same four levels; in 2025 the PHQ-8 ",
    "item stem was reworded (“how often did you …” instead of “how often were you bothered by …”), with the items and response options unchanged. 2022 values: outer-fold predictions ",
    "of the household-blocked cross-validation (first fold assignment) with selection within folds; calibration was not estimated for M1F and M1V. Detection yield, selected %s adults ",
    "per 1000 eligible adults; at 10%%, 20%% and 30%% capacity, 100, 200 and 300 of 1000 eligible adults are invited; primary contrast, M1 − M0 at 20%% capacity. Calibration intercept, ",
    "intercept with the logit of the predicted probability as an offset; observed/expected, weighted. 95%% CI: 2025, household bootstrap of the 2025 sample (%s replicates) with the ",
    "models held fixed; 2022, paired household bootstrap (%s replicates), conditional on fitted models and folds. Both waves are cross-sectional. AUC, area under the receiver operating ",
    "characteristic curve.")
  r1_tablo(disp, "TableR1-T5_temporal_2025", "Table R1-T5. Temporal validation of the 2022 models in the 2025 wave of the Türkiye Health Survey, with the corresponding 2022 values.",
           ust = list(degerler = c("Measure", "Strategy"), genislik = c(1, 5), dikey = 1L), grup_satir = grup_i, girinti = setdiff(seq_len(nrow(disp)), grup_i), yatay = TRUE,
           notlar = sprintf(not_metni, bicim_n(nrow(a)), bicim_n(uniqueN(a$hh)), bicim_sayi(100 * say$p, 2), bicim_n(rb$n), bicim_n(rb$hane), bicim_sayi(100 * rb$p, 2), r1_pozitif,
                            bicim_n(rb$B), bicim_n(B_boot)))
}

t_r1_t9 <- function(ra) {
  r <- ra$tablo
  kol <- c("c10", "c20", "c30", "dAUC")
  hd <- function(o) if (o == "dAUC") 3L else 2L
  bas <- function(et) as.data.table(c(list(a = et), setNames(as.list(rep("", length(kol))), kol)))
  blok <- function(t) {
    x <- function(o) r[tur == t & olcu == o]
    rbind(as.data.table(c(list(a = "Difference (95% CI)"), setNames(lapply(kol, function(o) bicim_ga(x(o)$tahmin, x(o)$alt, x(o)$ust, hd(o))), kol))),
          as.data.table(c(list(a = "Bootstrap SD"), setNames(lapply(kol, function(o) bicim_sayi(x(o)$b_sd, hd(o) + 1L)), kol))),
          as.data.table(c(list(a = "Monte Carlo error: lower limit; upper limit; SD"),
                          setNames(lapply(kol, function(o) paste(bicim_sayi(x(o)$mc_alt, hd(o) + 1L), bicim_sayi(x(o)$mc_ust, hd(o) + 1L), bicim_sayi(x(o)$mc_sd, hd(o) + 1L), sep = "; ")), kol))))
  }
  B_k <- r[tur == "kosullu" & olcu == "c20", B]
  B_y <- r[tur == "yeniden" & olcu == "c20", B]
  disp <- rbind(bas(sprintf("Conditional on fitted models and folds (submitted; %s replicates)", bicim_n(B_k))), blok("kosullu"),
                bas(sprintf("Models and folds refitted in each replicate (%s replicates; %s failed)", bicim_n(B_y), bicim_n(ra$basarisiz))), blok("yeniden"))
  grup_i <- c(1L, 5L)
  setnames(disp, c("Measure", "10% capacity", "20% capacity", "30% capacity", "Difference in weighted AUC"))
  not_metni <- paste0(
    "Point estimates are those of the submitted analysis (first fold assignment). Conditional bootstrap: households resampled with the fitted models and fold assignments held fixed. ",
    "Refitting bootstrap: households resampled with replacement, ten household-blocked folds rebuilt and M0 and M1 refitted in every fold of every replicate with the submitted priors ",
    "and selection rule (1000 warm-up and 1500 sampling iterations, 4 chains); the number of replicates (B = %s) was fixed before any replicate difference was viewed. A replicate with ",
    "a fit that did not converge after one refit (R-hat > 1.01 or divergent transitions) was counted as failed and not replaced. 95%% CI, percentile; SD, standard deviation of the ",
    "replicate differences. Monte Carlo error: replicates split into 10 equal groups; SD of the group values divided by √10. Detection yield, selected %s adults per 1000 eligible ",
    "adults. AUC, area under the receiver operating characteristic curve.")
  r1_tablo(disp, "TableR1-T6_refit_bootstrap", "Table R1-T6. Household bootstrap of the primary contrast (M1 − M0) with and without refitting of the models and folds.",
           ust = list(degerler = c("Measure", "Difference in detection yield per 1000 eligible adults", "Difference in weighted AUC"), genislik = c(1, 3, 1), dikey = c(1L, 5L)),
           grup_satir = grup_i, girinti = setdiff(seq_len(nrow(disp)), grup_i), yatay = TRUE,
           notlar = sprintf(not_metni, bicim_n(ra$B), r1_pozitif))
}

t_r1_t10 <- function(ae2) {
  kb <- ae2$katlar
  disp <- kb[, .(a = ifelse(is.na(kat), "All folds", as.character(kat)), b = bicim_n(n), c = bicim_n(hane), d = bicim_n(pozitif), e = bicim_sayi(agirlik_payi, 1), f = bicim_sayi(yayginlik, 2))]
  setnames(disp, c("Fold", "Adults", "Households", "PHQ-8-positive adults", "Share of the weighted eligible population, %", "Weighted prevalence of PHQ-8 ≥ 10, %"))
  r1_tablo(disp, "TableR1-T7_kat_bilesimi", "Table R1-T7. Composition of the ten household-blocked folds of the primary cross-validation assignment.",
           notlar = "Folds of the first (primary) fold assignment, formed at the household level so that each evaluation fold contains only households absent from its training set. Counts are unweighted; shares and prevalence use the individual survey weight.")
}

ae_onislem_ozet <- function(ae1) {
  kb <- ae1$kat_bilgi
  oran <- c(kb$gun_prior_sd_yurume / sd_b_ana[["yurume"]], kb$gun_prior_sd_bisiklet / sd_b_ana[["bisiklet"]], kb$gun_prior_sd_spor / sd_b_ana[["spor"]])
  list(gelir_ayni = all(kb$gelir_grubu_degisen == 0L), gelir_degisen_max = max(kb$gelir_grubu_degisen), gun_oran_min = min(oran), gun_oran_max = max(oran), gun_sapma_max_yuzde = 100 * max(abs(oran - 1)))
}

t_r1_t11 <- function(ae1, ae3) {
  oz <- ae_onislem_ozet(ae1)
  onislem_cumle <- if (oz$gelir_ayni) sprintf(" The recomputed boundaries equaled the whole-frame boundaries in all ten training folds, and the recomputed prior scales differed from the whole-frame values by at most %s%%.", bicim_sayi(oz$gun_sapma_max_yuzde, 1)) else
    sprintf(" The recomputed boundaries moved up to %s adults per fold to another income group, and the recomputed prior scales differed from the whole-frame values by at most %s%%.", bicim_n(oz$gelir_degisen_max), bicim_sayi(oz$gun_sapma_max_yuzde, 1))
  bas <- function(et) data.table(a = et, b = "", c = "", d = "", e = "")
  satir <- function(et, fk, af, k) data.table(a = et, b = r1_ga(r1_sec(fk, k, 0.10)), c = r1_ga(r1_sec(fk, k, 0.20)), d = r1_ga(r1_sec(fk, k, 0.30)), e = r1_ga(af[karsilastirma == k], 3))
  birincil_f <- fark_oz[olcu == "fark" & karsilastirma %in% c("M1 − M0", "M2 − M1"), .(karsilastirma, c, tahmin, alt, ust)]
  birincil_a <- performans[olcu == "AUC" & model %in% c("M1 − M0", "M2 − M1"), .(karsilastirma = model, tahmin, alt, ust)]
  disp <- rbind(bas("Primary analysis"),
                satir("M1 − M0 (primary contrast)", birincil_f, birincil_a, "M1 − M0"), satir("M2 − M1", birincil_f, birincil_a, "M2 − M1"),
                bas("Income groups and day-count prior scales computed within training folds"),
                satir("M1 − M0", ae1$fark, ae1$auc_fark, "M1 − M0"), satir("M2 − M1", ae1$fark, ae1$auc_fark, "M2 − M1"),
                bas(sprintf("Adults without self-reported depression in the previous 12 months (n = %s)", bicim_n(ae3$ozet$n))),
                satir("M1 − M0", ae3$fark, ae3$auc_fark, "M1 − M0"))
  grup_i <- c(1L, 4L, 7L)
  setnames(disp, c("Analysis and contrast", "10% capacity", "20% capacity", "30% capacity", "Difference in weighted AUC (95% CI)"))
  r1_tablo(disp, "TableR1-T8_ek_duyarlilik", "Table R1-T8. Sensitivity of the model contrasts to fold-specific preprocessing and to the exclusion of adults with self-reported depression.",
           ust = list(degerler = c("Analysis and contrast", "Difference in detection yield per 1000 eligible adults (95% CI)", "Difference in weighted AUC (95% CI)"), genislik = c(1, 3, 1), dikey = c(1L, 5L)),
           grup_satir = grup_i, girinti = setdiff(seq_len(nrow(disp)), grup_i), yatay = TRUE,
           notlar = sprintf("First (primary) fold assignment. Within training folds: the income-group boundaries (weighted band shares closest to 20%%, 40%%, 60%% and 80%%) and the day-count prior scales (the form selected in the primary analysis, with the training-fold SD) were computed in each training fold and applied to its evaluation fold; M0, M1 and M2 were refitted in every fold with the primary seeds.%s Without self-reported depression: M0 and M1 refitted in the primary folds restricted to these adults (PHQ-8-positive, n = %s; weighted prevalence %s%%). Detection yield, selected %s adults per 1000 eligible adults; at 10%%, 20%% and 30%% capacity, 100, 200 and 300 of 1000 eligible adults are invited. 95%% CI, paired household bootstrap (%s replicates), conditional on fitted models and folds. AUC, area under the receiver operating characteristic curve.",
                            onislem_cumle, bicim_n(ae3$ozet$pozitif), bicim_sayi(ae3$ozet$yayginlik, 2), r1_pozitif, bicim_n(B_boot)))
}

kayitlar <- function(x) unname(lapply(seq_len(nrow(x)), function(i) as.list(x[i])))

rev1_sayilar_yaz <- function(rev1) {
  yol <- "Results/sayilar.json"
  kok <- fromJSON(yol, simplifyVector = FALSE)
  k <- rev1$kapi$onbellekli
  a_ar <- duyarlilik[kod == "A_aralik" & karsilastirma == "M1 − M0" & abs(c - 0.20) < 1e-9]
  a_sec <- duyarlilik[kod %in% c("primary", paste0("A_r", 2:5)) & karsilastirma == "M1 − M0" & abs(c - 0.20) < 1e-9 & olcu == "fark"]
  mt <- model_temelli[buyukluk == "Delta(0.20) = M1 − M0"]
  mc <- mc_ozet[karsilastirma == "M1 − M0"]
  dk <- fread(file.path(rev1_dizin$sonuc, "rb_donuk_modeller.csv"), colClasses = list(character = "zaman"))
  re <- rev1$re
  ek <- copy(re$etkilenen$kisi)[n < 20, `:=`(n = NA_integer_, agirlikli_yuzde = NA_real_, yuzde_agirliksiz = NA_real_)]
  cz <- copy(rev1$rd$capraz)[n < 20, `:=`(n = NA_integer_, agirlik = NA_real_, agirlikli_yuzde = NA_real_)]
  grp <- copy(rev1$sinir$grup)[n_pozitif_etkin < 20, `:=`(n_pozitif_etkin = NA_real_, pozitif_pay = NA_real_, pozitif_per1000 = NA_real_)]
  kap_sec <- function(x) x[abs(c - 0.1) < 1e-9 | abs(c - 0.2) < 1e-9 | abs(c - 0.3) < 1e-9]
  blok <- list(
    olusturma = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
    kapsam = if (is.null(rev1$ra_yeni) && is.null(rev1$rb_yeni)) "Revizyon 1. Yapılanlar: kapı, RC + MAS, sınır geçişi, RD (PHQ-6), RE (eşdeğer gelir), figür okunurluğu. Yeniden uydurmalı hane bootstrapı (RA) ve TSA 2025 doğrulaması (RB) yazar kararıyla yapılmadı." else "Revizyon 1. Yapılanlar: kapı, RC + MAS, sınır geçişi, RD (PHQ-6), RE (eşdeğer gelir), figür okunurluğu; K53 ile yeniden açılan RA (yalın, yeniden uydurmalı hane bootstrapı; M0 ve M1) ve RB (TSA 2025 temporal validation).",
    kapi = list(taban = "Teslim v1.0.0 sayilar.json (rev1 bloğu dışarıda)", zaman_disi_anahtar = k$zaman_disi_anahtar, bit_duzeyinde_ayni = k$zaman_disi_ayni, son_bit_farkli = k$zaman_disi_farkli,
                en_buyuk_mutlak_fark = k$en_buyuk_mutlak_fark, yalniz_eskide = k$yalniz_eskide, yalniz_yenide = k$yalniz_yenide, bilinen_tutan = k$bilinen_tutan, bilinen_toplam = k$bilinen_toplam,
                csv_toplam = k$csv_toplam, csv_metin_ayni = k$csv_metin_ayni, csv_en_buyuk_goreli_fark_sifirdan_uzak = k$csv_goreli_sifirdan_uzak,
                csv_en_buyuk_mutlak_fark = k$csv_mutlak, csv_sifira_yakin_en_buyuk_mutlak_fark = k$csv_sifira_yakin_mutlak,
                kat_birden_cok_katta_hane = sum(rev1$kapi$kat_hane$birden_cok_katta), model_anahtari = gonderilmis_model_anahtari),
    ra_yerine = list(bes_atama_ortalama = a_ar$tahmin, bes_atama_min = a_ar$alt, bes_atama_max = a_ar$ust, bes_atama_alt_sinir_min = min(a_sec$alt), bes_atama_alt_sinir_max = max(a_sec$alt),
                     bes_atama_ust_sinir_min = min(a_sec$ust), bes_atama_ust_sinir_max = max(a_sec$ust),
                     model_temelli_medyan = mt$medyan, model_temelli_alt = mt$alt, model_temelli_ust = mt$ust, model_temelli_cekilis = mt$cekilis,
                     model_temelli_kosul = "conditional on the fixed data and fold assignments",
                     mc_sd = mc$mc_sd, mc_en_buyuk_sapma = mc$mc_en_buyuk_sapma, mc_tekrar = mc$tekrar),
    ra = if (is.null(rev1$ra_yeni)) NULL else with(rev1$ra_yeni, list(B = B, B_sabitlenme = paste(kilit$zaman, "+03"), B_kurali = kilit$kural, tamamlanan = tamamlanan, basarili = basarili, basarisiz = basarisiz,
                                                                     eksik = eksik, yeniden_uyum = yeniden_uyum, diverjans = diverjans, rhat_max = rhat_max, tohum_taban = 20261201L,
                                                                     ayar = "1000 warm-up + 1500 sampling, 4 chains, adapt_delta 0.9", dakika_ort = dakika_ort,
                                                                     kontrol = as.list(rev1$ra$kontrol[, .(durum, Delta_c20, dAUC, rhat_max, diverjans_toplam, dakika)]),
                                                                     ozet = kayitlar(tablo[, .(tur, olcu, tahmin, alt, ust, b_medyan, b_sd, B, mc_alt, mc_ust, mc_sd)]))),
    rb = if (is.null(rev1$rb_yeni)) list(yapildi = FALSE, donuk_modeller = kayitlar(dk[, .(model, sha256, zaman, n_egitim, yordayici)])) else
      with(rev1$rb_yeni, list(yapildi = TRUE, ad = "temporal validation", donuk_modeller = kayitlar(dk[, .(model, sha256, zaman, n_egitim, yordayici)]), esleme_kilidi = kilit$zaman,
                              esleme_sha256 = kilit$esleme_sha256, n = n, hane = hane, pozitif = pozitif, p = p, gelir_kesim = as.list(kilit$gelir_kesim), B = B, tohum = tohum, secim = secim,
                              D = kayitlar(kap_sec(egri)[, .(strateji, c, olcu, tahmin, alt, ust, b_medyan, b_sd)]),
                              fark = kayitlar(fark[, .(karsilastirma, c, olcu, tahmin, alt, ust, b_medyan, b_sd)]),
                              auc = kayitlar(auc[, .(model, tahmin, alt, ust, b_medyan, b_sd)]), auc_fark = kayitlar(auc_fark[, .(karsilastirma, tahmin, alt, ust, b_medyan, b_sd)]),
                              kalibrasyon = kayitlar(kal[, .(model, olcu, tahmin, alt, ust, b_medyan, b_sd)]))),
    rc = list(fark = kayitlar(kap_sec(rev1$rc$fark)[, .(karsilastirma, c, tahmin, alt, ust, b_medyan, B)]),
              auc_fark = kayitlar(rev1$rc$auc_fark[, .(karsilastirma, tahmin, alt, ust, b_medyan)]), auc = kayitlar(rev1$rc$auc[, .(model, tahmin, alt, ust)])),
    mas = list(yordayicilar = rev1$mas$yordayici, fark = kayitlar(rev1$mas$fark[, .(karsilastirma, c, tahmin, alt, ust, b_medyan, B)]),
               auc_fark = kayitlar(rev1$mas$auc_fark[, .(karsilastirma, tahmin, alt, ust, b_medyan)]), auc = kayitlar(rev1$mas$auc[, .(model, tahmin, alt, ust)])),
    sinir = list(kural = rev1$sinir$kural, kesirli = rev1$sinir$kesirli, tum = as.list(rev1$sinir$tum[, .(n_etkin, n_pozitif_etkin, per1000, pozitif_pay, pozitif_per1000)]),
                 gruplar = kayitlar(grp), m0_sira = kayitlar(rev1$sinir$sira), beslenme = kayitlar(rev1$sinir$kategori)),
    rd = list(p6 = rev1$rd$p6, p8 = say$p, D = kayitlar(rev1$rd$D), fark = kayitlar(rev1$rd$fark[, .(karsilastirma, c, tahmin, alt, ust, b_medyan)]),
              fark_phq8 = kayitlar(rev1$rd$fark_phq8[, .(karsilastirma, c, tahmin, alt, ust, b_medyan)]), duyarlilik = kayitlar(rev1$rd$duyarlilik),
              auc = kayitlar(rev1$rd$auc), auc_fark = kayitlar(rev1$rd$auc_fark[, .(karsilastirma, tahmin, alt, ust, b_medyan)]), capraz = kayitlar(cz), korelasyon = kayitlar(rev1$rd$kor)),
    re = list(kural = re$kural, ust_bant = re$ust_bant, etkilenen = kayitlar(ek[, .(durum, n, yuzde_agirliksiz, agirlikli_yuzde)]), hane = kayitlar(re$etkilenen$hane),
              birincil_D = kayitlar(kap_sec(egri_oz[strateji %in% c("M0", "M1") & olcu == "D", .(strateji, c, tahmin, alt, ust)])),
              senaryolar = lapply(re$senaryolar, function(s) list(bilinmeyen_agirlik = s$bilinmeyen_agirlik, kesim_tl = as.list(s$kesim), pay = kayitlar(s$pay[, .(gelir5e, agirlikli_yuzde)]),
                                                                   ayni_grup = s$ayni, ayni_ya_da_komsu = s$ayni_komsu, D = kayitlar(s$D[, .(strateji, c, tahmin, alt, ust)]),
                                                                   fark = kayitlar(s$fark[, .(karsilastirma, c, tahmin, alt, ust, b_medyan)])))))
  ae_d <- file.path(rev1_dizin$veri, "ae")
  if (all(file.exists(file.path(ae_d, c("ae1_sonuc.rds", "ae2_sonuc.rds", "ae3_sonuc.rds"))))) {
    ae1 <- readRDS(file.path(ae_d, "ae1_sonuc.rds")); ae2 <- readRDS(file.path(ae_d, "ae2_sonuc.rds")); ae3 <- readRDS(file.path(ae_d, "ae3_sonuc.rds"))
    blok$ae <- list(katlar = kayitlar(ae2$katlar), depresyon = as.list(ae2$depresyon),
                    icfold = list(fark = kayitlar(kap_sec(ae1$fark)[, .(karsilastirma, c, tahmin, alt, ust, b_medyan, B)]), auc_fark = kayitlar(ae1$auc_fark[, .(karsilastirma, tahmin, alt, ust, b_medyan)]),
                                  kat_bilgi = kayitlar(ae1$kat_bilgi), onislem = ae_onislem_ozet(ae1)),
                    depresyonsuz = list(ozet = as.list(ae3$ozet), fark = kayitlar(kap_sec(ae3$fark)[, .(karsilastirma, c, tahmin, alt, ust, b_medyan, B)]),
                                        auc_fark = kayitlar(ae3$auc_fark[, .(karsilastirma, tahmin, alt, ust, b_medyan)])))
  }
  kok$rev1 <- blok
  write_json(kok, yol, auto_unbox = TRUE, digits = NA, pretty = TRUE, null = "null", na = "null")
  rev1_log("sayilar.json: rev1 bloğu yazıldı")
  invisible(blok)
}

rev1_ciktilar <- function(rev1) {
  r1_tablo_baslat()
  t_r1_t4(rev1$rc, rev1$mas)
  t_r1_t5(rev1$sinir)
  t_r1_t6(rev1$rd)
  t_r1_t7(rev1$re)
  if (!is.null(rev1$rb_yeni)) t_r1_t8(rev1$rb_yeni, rev1$rc)
  if (!is.null(rev1$ra_yeni)) {
    t_r1_t9(rev1$ra_yeni)
    tk <- rev1$ra_yeni$tekrarlar
    fwrite(tk[, c("b", grep("^(D_M0_c|D_M1_c|Delta_c)", names(tk), value = TRUE), "dAUC"), with = FALSE], file.path(rev1_dizin$sonuc, "ra_tekrarlar.csv"))
    fwrite(tk[, .(b, durum, n_satir, n_hane_tekil, dakika, rhat_max, diverjans_toplam, yeniden_uyum, auc_M0, auc_M1)], file.path(rev1_dizin$veri, "ra", "ra_tekrar_tanilari.csv"))
    fwrite(rev1$ra_yeni$tablo, file.path(rev1_dizin$sonuc, "TableR1-T6_refit_bootstrap_ozet.csv"))
  }
  ae_d <- file.path(rev1_dizin$veri, "ae")
  if (file.exists(file.path(ae_d, "ae2_sonuc.rds"))) t_r1_t10(readRDS(file.path(ae_d, "ae2_sonuc.rds")))
  if (file.exists(file.path(ae_d, "ae1_sonuc.rds")) && file.exists(file.path(ae_d, "ae3_sonuc.rds"))) t_r1_t11(readRDS(file.path(ae_d, "ae1_sonuc.rds")), readRDS(file.path(ae_d, "ae3_sonuc.rds")))
  r1_tablo_bitir()
  rev1_sayilar_yaz(rev1)
  writeLines(c(capture.output(sessionInfo()), "", sprintf("CmdStan: %s (%s)", cmdstanr::cmdstan_version(), basename(cmdstanr::cmdstan_path()))), file.path(rev1_dizin$sonuc, "sessionInfo.txt"))
  writeLines(system2(rev1_python(), c("-I", shQuote(normalizePath("Codes/python_ortam.py"))), stdout = TRUE), file.path(rev1_dizin$sonuc, "python_ortam.txt"))
  rev1_log("Çıktılar: ", paste(r1_tablo_listesi, collapse = ", "))
  invisible(TRUE)
}
