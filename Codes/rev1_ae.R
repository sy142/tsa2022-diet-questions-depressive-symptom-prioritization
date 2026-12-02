ae_dizin <- file.path(rev1_dizin$veri, "ae")
dir.create(ae_dizin, showWarnings = FALSE, recursive = TRUE)
ae_karsitlik_icfold <- list(c("M1", "M0"), c("M2", "M1"))
ae_karsitlik_dep <- list(c("M1", "M0"))
ae_gun_carpan <- unname(sd_b_ana[gunler] * vapply(gunler, function(v) sqrt(sum(a$w * (a[[v]] - sum(a$w * a[[v]]) / sum(a$w))^2) / sum(a$w)), 0))

ae_agirlikli_sd <- function(x, ww) sqrt(sum(ww * (x - sum(ww * x) / sum(ww))^2) / sum(ww))

ae_is_tanim <- function(model, kat) {
  data.table(model = model, varyant = "ana", tekrar = 1L, kat = kat, sag = model, agirlikli = FALSE, cek_sakla = FALSE, warmup = 1000L, ornek = 6000L,
             tohum = vapply(kat, function(k) cv_tohum(model, "ana", 1L, k), 0L))
}

ae_kat_bilesimi <- function() {
  kb <- a[, .(n = .N, hane = uniqueN(hh), pozitif = sum(phq_pos), agirlik = sum(w), pozitif_agirlik = sum(w * phq_pos)), keyby = .(kat = kat_r1)]
  kb[, `:=`(agirlik_payi = 100 * agirlik / sum(agirlik), yayginlik = 100 * pozitif_agirlik / agirlik)]
  toplam <- a[, .(kat = NA_integer_, n = .N, hane = uniqueN(hh), pozitif = sum(phq_pos), agirlik = sum(w), pozitif_agirlik = sum(w * phq_pos))][, `:=`(agirlik_payi = 100, yayginlik = 100 * pozitif_agirlik / agirlik)]
  kb <- rbind(kb, toplam)
  stopifnot(kb[!is.na(kat), sum(n)] == nrow(a), min(kb$pozitif) >= 20)
  dep <- a[, .(n_dep = sum(depresyon == 1L), yuzde_dep = 100 * sum(w * (depresyon == 1L)) / sum(w), n_dep_poz = sum(depresyon == 1L & phq_pos == 1L))]
  fwrite(kb[, .(kat, n, hane, pozitif, agirlik_payi, yayginlik)], file.path(rev1_dizin$sonuc, "ae_kat_bilesimi.csv"))
  rev1_log(sprintf("AE.2: birincil kat ataması, kat başına n %d–%d, PHQ-8 ≥ 10 %d–%d; AE.3: uygun grupta son 12 ayda depresyon bildiren %d kişi (ağırlıklı %%%.2f)",
                   min(kb[!is.na(kat), n]), max(kb[!is.na(kat), n]), min(kb[!is.na(kat), pozitif]), max(kb[!is.na(kat), pozitif]), dep$n_dep, dep$yuzde_dep))
  list(katlar = kb, depresyon = dep)
}

ae_kat_verisi <- function(k) {
  egt <- a$kat_r1 != k
  gk <- gelir_bantlari_kur(a$gelir_bant[egt], a$w[egt])
  a_k <- copy(a)
  a_k[, gelir5 := factor(1L + vapply(gelir_bant, function(b) sum(b > gk$kesim), 0L), levels = 1:5)]
  X_k <- tasarim_kur(a_k[, .(gelir5)])
  for (s in blok$gel) set(a_k, j = s, value = X_k[, s])
  gun_sd_k <- vapply(gunler, function(v) ae_agirlikli_sd(a[[v]][egt], a$w[egt]), 0)
  sd_k <- sd_b_ana
  sd_k[gunler] <- ae_gun_carpan / gun_sd_k
  degisen <- sum(as.integer(as.character(a_k$gelir5)) != as.integer(as.character(a$gelir5)))
  list(a = a_k, sd = sd_k, kesim = gk$kesim, gun_sd = gun_sd_k, degisen_gelir = degisen)
}

ae_icfold <- function() {
  t0 <- Sys.time()
  modeller <- c("M0", "M1", "M2")
  tahmin <- list()
  tani <- list()
  kat_bilgi <- list()
  for (k in 1:10) {
    kv <- ae_kat_verisi(k)
    anahtar <- paste0("ae1k", k, substr(rlang::hash(list(as.matrix(kv$a[, colnames(X), with = FALSE]), kv$sd, a$phq_pos, a$w, a$hh, a$kat_r1, sag[modeller], deparse(prior_kur))), 1, 6))
    ortam <- cv_ortami(kv$a, anahtar, file.path(rev1_onbellek, "cv_ae1"))
    ortam$sd_b_ana <- kv$sd
    cv <- cv_isleri_kos(rbindlist(lapply(modeller, ae_is_tanim, kat = k)), ortam = ortam, etiket = sprintf("AE.1 kat %d (katta hesaplanan gelir kesimleri ve gün öncelleri)", k))
    tahmin[[k]] <- cv$tahmin
    tani[[k]] <- cv$tani
    kat_bilgi[[k]] <- data.table(kat = k, kesim = paste(kv$kesim, collapse = ", "), gelir_grubu_degisen = kv$degisen_gelir,
                                 gun_prior_sd_yurume = kv$sd[["yurume"]], gun_prior_sd_bisiklet = kv$sd[["bisiklet"]], gun_prior_sd_spor = kv$sd[["spor"]])
  }
  tahmin <- rbindlist(tahmin)
  tani <- rbindlist(tani)
  skorlar <- setNames(lapply(modeller, function(m) skor_sutunu(tahmin, m)), modeller)
  tabakalar <- setNames(rep(list(a$kat_r1), length(modeller)), modeller)
  kb <- kapasite_boot(skorlar, tabakalar, y, kap_izgara, "ae1")
  fark <- fark_ozeti(kb$egri, ae_karsitlik_icfold)
  ab <- auc_boot(skorlar, y, "ae1")
  auc_f <- auc_fark_ozeti(ab, ae_karsitlik_icfold)
  kat_bilgi <- rbindlist(kat_bilgi)
  fwrite(tani, file.path(rev1_dizin$denetim, "ae1_cv_tanilari.csv"))
  fwrite(kat_bilgi, file.path(rev1_dizin$denetim, "ae1_kat_onislemleri.csv"))
  f20 <- fark[karsilastirma == "M1 − M0" & abs(c - 0.20) < 1e-12]
  rev1_log(sprintf("AE.1 bitti: katta hesaplanan ön işlemeyle M1 − M0 (0,20) = %.3f (%.3f, %.3f); yakınsamayan uyum %d; %.1f dk",
                   f20$tahmin, f20$alt, f20$ust, tani[, sum(!(rhat_max <= 1.01 & diverjans == 0))], as.numeric(difftime(Sys.time(), t0, units = "mins"))))
  sonuc <- list(fark = fark, auc_fark = auc_f, kat_bilgi = kat_bilgi, tani = tani)
  saveRDS(sonuc, file.path(ae_dizin, "ae1_sonuc.rds"))
  sonuc
}

ae_kapasite_boot <- function(skorlar, tabakalar, yy, ww, hhi, kapasiteler, parca = 100L) {
  hesap <- function(Wm, bler) {
    WY <- Wm * yy
    out <- rbindlist(lapply(names(skorlar), function(st) {
      fl <- tabakali_secim(skorlar[[st]], Wm, kapasiteler, tabakalar[[st]])
      rbindlist(lapply(seq_along(kapasiteler), function(k) data.table(b = bler, strateji = st, c = kapasiteler[k], yakalanan = colSums(fl[[k]] * WY))))
    }))
    list(egri = out, toplam = data.table(b = bler, toplam = colSums(Wm), pozitif = colSums(WY)))
  }
  nokta <- hesap(matrix(ww, ncol = 1L), 0L)
  parcalar <- split(seq_len(B_boot), ceiling(seq_len(B_boot) / parca))
  plan(multisession, workers = rev1_isci)
  on.exit(plan(sequential), add = TRUE)
  girdiler <- lapply(parcalar, function(cols) list(cols = cols, Wm = ww * Mh[hhi, cols, drop = FALSE]))
  bs <- future_map(girdiler, function(x) hesap(x$Wm, x$cols), .options = furrr_options(seed = NULL, scheduling = Inf, packages = "data.table"))
  plan(sequential)
  sonuc <- list(egri = rbind(nokta$egri, rbindlist(lapply(bs, `[[`, "egri"))), toplam = rbind(nokta$toplam, rbindlist(lapply(bs, `[[`, "toplam"))))
  sonuc$egri <- merge(sonuc$egri, sonuc$toplam, by = "b")
  sonuc$egri[, D := 1000 * yakalanan / toplam]
  sonuc
}

ae_depresyon <- function() {
  t0 <- Sys.time()
  modeller <- c("M0", "M1")
  sec <- a$depresyon == 0L
  a_d <- a[sec]
  anahtar <- paste0("ae3", substr(rlang::hash(list(as.matrix(a_d[, colnames(X), with = FALSE]), a_d$phq_pos, a_d$w, a_d$hh, a_d$kat_r1, sag[modeller], sd_b_ana, deparse(prior_kur))), 1, 6))
  ortam <- cv_ortami(a_d, anahtar, file.path(rev1_onbellek, "cv_ae3"))
  cv <- cv_isleri_kos(rbindlist(lapply(modeller, ae_is_tanim, kat = 1:10)), ortam = ortam, etiket = "AE.3 (son 12 ayda depresyon bildirmeyenler)")
  skorlar <- setNames(lapply(modeller, function(m) skor_sutunu(cv$tahmin, m, kimlik = a_d$id)), modeller)
  tabakalar <- setNames(rep(list(a_d$kat_r1), length(modeller)), modeller)
  hhi <- hh_i[sec]
  kb <- ae_kapasite_boot(skorlar, tabakalar, a_d$phq_pos, a_d$w, hhi, kap_izgara)
  fark <- fark_ozeti(kb$egri, ae_karsitlik_dep)
  nokta <- data.table(b = 0L, as.data.table(lapply(skorlar, function(s) auc_agirlikli(s, a_d$phq_pos, a_d$w))))
  ab <- rbind(nokta, rbindlist(lapply(split(seq_len(B_boot), ceiling(seq_len(B_boot) / 200L)), function(cols) {
    Wm <- a_d$w * Mh[hhi, cols, drop = FALSE]
    data.table(b = cols, as.data.table(lapply(skorlar, function(s) auc_agirlikli(s, a_d$phq_pos, Wm))))
  })))
  auc_f <- auc_fark_ozeti(ab, ae_karsitlik_dep)
  ozet <- data.table(n = nrow(a_d), hane = uniqueN(a_d$hh), pozitif = sum(a_d$phq_pos), yayginlik = 100 * sum(a_d$w * a_d$phq_pos) / sum(a_d$w),
                     D_M0_20 = kb$egri[b == 0 & strateji == "M0" & abs(c - 0.2) < 1e-12, D], D_M1_20 = kb$egri[b == 0 & strateji == "M1" & abs(c - 0.2) < 1e-12, D])
  fwrite(cv$tani, file.path(rev1_dizin$denetim, "ae3_cv_tanilari.csv"))
  f20 <- fark[abs(c - 0.20) < 1e-12]
  rev1_log(sprintf("AE.3 bitti: depresyon bildirmeyenler n = %d, PHQ-8 ≥ 10 %d (%%%.2f); M1 − M0 (0,20) = %.3f (%.3f, %.3f); %.1f dk",
                   ozet$n, ozet$pozitif, ozet$yayginlik, f20$tahmin, f20$alt, f20$ust, as.numeric(difftime(Sys.time(), t0, units = "mins"))))
  sonuc <- list(fark = fark, auc_fark = auc_f, ozet = ozet, tani = cv$tani)
  saveRDS(sonuc, file.path(ae_dizin, "ae3_sonuc.rds"))
  sonuc
}
