rc_karsitliklar <- list(c("M1F", "M0"), c("M1V", "M0"), c("M1", "M1V"), c("M1", "M1F"), c("M1", "M0"))

rc_kos <- function() {
  cv <- cv_isleri_kos(rbind(rev1_is_tanim("M1F"), rev1_is_tanim("M1V")), etiket = "RC (M1F, M1V; tekrar 1)")
  fwrite(cv$tani, file.path(rev1_dizin$denetim, "rc_cv_tanilari.csv"))
  skorlar <- list(M0 = skor$M0, M1 = skor$M1, M1F = skor_sutunu(cv$tahmin, "M1F"), M1V = skor_sutunu(cv$tahmin, "M1V"))
  tabakalar <- setNames(rep(list(a$kat_r1), 4), names(skorlar))
  kb <- kapasite_boot(skorlar, tabakalar, y, kap_izgara, "rc")
  fark <- fark_ozeti(kb$egri, rc_karsitliklar)
  egri <- kb$egri[, .(tahmin = D[b == 0], alt = alt(D[b > 0]), ust = ust(D[b > 0])), by = .(strateji, c)]
  ab <- auc_boot(skorlar, y, "rc")
  auc_f <- auc_fark_ozeti(ab, rc_karsitliklar)
  auc_m <- rbindlist(lapply(names(skorlar), function(m) data.table(model = m, tahmin = ab[[m]][ab$b == 0], alt = alt(ab[[m]][ab$b > 0]), ust = ust(ab[[m]][ab$b > 0]))))
  gond <- fark_oz[karsilastirma == "M1 − M0" & c == 0.20 & olcu == "fark"]
  yeni <- fark[karsilastirma == "M1 − M0" & abs(c - 0.20) < 1e-12]
  stopifnot(abs(gond$tahmin - yeni$tahmin) < 1e-9, abs(gond$alt - yeni$alt) < 1e-9, abs(gond$ust - yeni$ust) < 1e-9)
  gond_auc <- performans[model == "M1 − M0" & olcu == "AUC"]
  yeni_auc <- auc_f[karsilastirma == "M1 − M0"]
  stopifnot(abs(gond_auc$tahmin - yeni_auc$tahmin) < 1e-12, abs(gond_auc$alt - yeni_auc$alt) < 1e-12, abs(gond_auc$ust - yeni_auc$ust) < 1e-12)
  fwrite(fark, file.path(rev1_dizin$sonuc, "rc_fark_kapasite.csv"))
  fwrite(egri, file.path(rev1_dizin$sonuc, "rc_D_kapasite.csv"))
  fwrite(rbind(auc_m[, .(karsilastirma = model, tahmin, alt, ust)], auc_f[, .(karsilastirma, tahmin, alt, ust)]), file.path(rev1_dizin$sonuc, "rc_auc.csv"))
  rev1_log(sprintf("RC koşullu: M1F − M0 (0.20) = %.3f; M1V − M0 = %.3f; M1 − M1V = %.3f; M1 − M1F = %.3f; M1 − M0 gönderilmişle birebir",
                   fark[karsilastirma == "M1F − M0" & abs(c - 0.2) < 1e-12, tahmin], fark[karsilastirma == "M1V − M0" & abs(c - 0.2) < 1e-12, tahmin],
                   fark[karsilastirma == "M1 − M1V" & abs(c - 0.2) < 1e-12, tahmin], fark[karsilastirma == "M1 − M1F" & abs(c - 0.2) < 1e-12, tahmin]))
  list(skorlar = skorlar, fark = fark, egri = egri, auc = auc_m, auc_fark = auc_f, tani = cv$tani)
}

siklik_kodlari <- c("7", "3", "4", "5", "6")

kucuk_hucre_kovasi <- function(n, esik = 20) {
  kova <- integer(length(n))
  k <- 1L
  acik <- 0
  for (j in seq_along(n)) {
    kova[j] <- k
    acik <- acik + n[j]
    if (acik == 0 || acik >= esik) {
      k <- k + 1L
      acik <- 0
    }
  }
  if (acik > 0) {
    onceki <- unique(kova[kova < k & vapply(kova, function(z) sum(n[kova == z]) > 0, NA)])
    if (length(onceki)) kova[kova == k] <- max(onceki)
  }
  kova
}

sinir_gecisi <- function() {
  f0 <- tabakali_secim(skor$M0, w, 0.20, a$kat_r1)
  f1 <- tabakali_secim(skor$M1, w, 0.20, a$kat_r1)
  mn <- pmin(f0, f1)
  mx <- pmax(f0, f1)
  parca <- list(ikisi = mn, yalniz_M0 = f0 - mn, yalniz_M1 = f1 - mn, hicbiri = 1 - mx)
  stopifnot(max(abs(Reduce(`+`, parca) - 1)) < 1e-12)
  kesirli <- c(M0 = sum(f0 > 0 & f0 < 1), M1 = sum(f1 > 0 & f1 < 1), ikisinde = sum(f0 > 0 & f0 < 1 & f1 > 0 & f1 < 1))
  W <- sum(w)
  grup <- rbindlist(lapply(names(parca), function(g) {
    gg <- parca[[g]]
    data.table(grup = g, n_etkin = sum(gg), n_pozitif_etkin = sum(gg * y), per1000 = 1000 * sum(w * gg) / W, pozitif_pay = sum(w * gg * y) / sum(w * gg),
               pozitif_per1000 = 1000 * sum(w * gg * y) / W)
  }))
  tum <- data.table(grup = "tum", n_etkin = nrow(a), n_pozitif_etkin = sum(y), per1000 = 1000, pozitif_pay = sum(w * y) / W, pozitif_per1000 = 1000 * sum(w * y) / W)
  sira_yuzde <- numeric(nrow(a))
  for (k in sort(unique(a$kat_r1))) {
    i <- which(a$kat_r1 == k)
    o <- order(-skor$M0[i])
    cw <- cumsum(w[i][o]) / sum(w[i])
    sira_yuzde[i[o]] <- ave(cw, skor$M0[i][o], FUN = max)
  }
  wq_g <- function(x, ww, p) vapply(p, function(pp) { o <- order(x); cw <- cumsum(ww[o]) / sum(ww); x[o][which(cw >= pp)[1]] }, 0)
  sira <- rbindlist(lapply(c("yalniz_M0", "yalniz_M1"), function(g) {
    gg <- parca[[g]]
    i <- gg > 0
    q <- wq_g(100 * sira_yuzde[i], (w * gg)[i], c(0.10, 0.25, 0.50, 0.75, 0.90))
    data.table(grup = g, n_etkin = sum(gg), q10 = q[1], q25 = q[2], q50 = q[3], q75 = q[4], q90 = q[5])
  }))
  kat_parca <- c(list(tum = rep(1, nrow(a))), parca[c("yalniz_M0", "yalniz_M1")])
  kategori <- rbindlist(lapply(names(kat_parca), function(g) {
    gg <- kat_parca[[g]]
    rbindlist(lapply(c("meyve", "sebze"), function(v) {
      x <- as.character(a[[v]])
      t <- data.table(duzey = x, ww = w * gg, nn = gg)[, .(n_etkin = sum(nn), agirlik = sum(ww)), by = duzey]
      t <- t[data.table(duzey = siklik_kodlari), on = "duzey"][is.na(n_etkin), `:=`(n_etkin = 0, agirlik = 0)]
      t[, kova := kucuk_hucre_kovasi(n_etkin)]
      t[, `:=`(kova_n = sum(n_etkin), kova_agirlik = sum(agirlik), kova_boyu = .N, kova_sonu = seq_len(.N) == .N), by = kova]
      t[, `:=`(grup = g, degisken = v, yuzde = 100 * kova_agirlik / sum(agirlik))]
      t[, gosterim := fcase(kova_n == 0, "sifir", !kova_sonu, "birlesik_alt", kova_boyu > 1, "birlesik", default = "deger")]
      t[, birlesik_duzeyler := paste(duzey, collapse = "+"), by = kova]
      t[]
    }))
  }))
  stopifnot(kategori[gosterim %in% c("deger", "birlesik"), all(kova_n >= 20)])
  kategori_yayin <- kategori[, .(grup, degisken, duzey, gosterim, birlesik_duzeyler = fifelse(gosterim %in% c("birlesik", "birlesik_alt"), birlesik_duzeyler, NA_character_),
                                 n_etkin = fifelse(gosterim %in% c("deger", "birlesik", "sifir"), kova_n, NA_real_),
                                 yuzde = fifelse(gosterim %in% c("deger", "birlesik", "sifir"), yuzde, NA_real_))]
  grup[, gosterilir := n_pozitif_etkin >= 20]
  fwrite(rbind(tum[, gosterilir := TRUE], grup), file.path(rev1_dizin$sonuc, "rc_sinir_gecisi_gruplar.csv"))
  fwrite(sira, file.path(rev1_dizin$sonuc, "rc_sinir_gecisi_M0_sira.csv"))
  fwrite(kategori_yayin, file.path(rev1_dizin$sonuc, "rc_sinir_gecisi_beslenme.csv"))
  rev1_log(sprintf("Sınır geçişi (0.20): ikisi %.1f, yalnız M0 %.1f, yalnız M1 %.1f, hiçbiri %.1f per 1000; kesirli kişi M0 %d, M1 %d, ikisinde %d",
                   grup$per1000[1], grup$per1000[2], grup$per1000[3], grup$per1000[4], kesirli[["M0"]], kesirli[["M1"]], kesirli[["ikisinde"]]))
  list(grup = grup, tum = tum, sira = sira, kategori = kategori_yayin, kesirli = as.list(kesirli),
       kural = "Kesirli seçimde en büyük örtüşme eşleştirmesi: ikisi = min(f0, f1), yalnız M0 = f0 − min, yalnız M1 = f1 − min, hiçbiri = 1 − max. Sıra yüzdeliği: kat içinde M0 puanı kişininkine eşit ya da ondan yüksek olanların ağırlıklı payı. n < 20 hücreler sıklık sırasında komşusuyla birleştirilir; gerçek sıfırlar gösterilir.")
}

rd_kos <- function() {
  y6 <- as.integer((a$phq8 - a$phq2) >= 8)
  st <- c("M0", "M1", "M2", "PHQ2")
  kb <- kapasite_boot(skor[st], tabaka[st], y6, kap3, "rd_phq6")
  eg <- copy(kb$egri)
  tp <- kb$toplam[, .(b, p6 = pozitif / toplam)]
  ek <- CJ(b = tp$b, c = kap3)[tp, on = "b"]
  eg <- rbind(eg[, .(b, strateji, c, D)], ek[, .(b, strateji = "rastgele", c, D = 1000 * c * p6)], ek[, .(b, strateji = "ideal", c, D = 1000 * pmin(c, p6))])
  D <- eg[, .(tahmin = D[b == 0], alt = alt(D[b > 0]), ust = ust(D[b > 0])), by = .(strateji, c)]
  fark <- fark_ozeti(eg, list(c("M1", "M0"), c("M2", "M1"), c("PHQ2", "M1"), c("PHQ2", "M0")))
  ab <- auc_boot(skor[st], y6, "rd_phq6")
  auc_m <- rbindlist(lapply(st, function(m) data.table(model = m, tahmin = ab[[m]][ab$b == 0], alt = alt(ab[[m]][ab$b > 0]), ust = ust(ab[[m]][ab$b > 0]))))
  auc_f <- auc_fark_ozeti(ab, list(c("M1", "M0"), c("PHQ2", "M1")))
  p6 <- sum(w * y6) / sum(w)
  capraz <- data.table(phq8_pozitif = y, phq6_pozitif = y6, w = w)[, .(n = .N, agirlik = sum(w)), by = .(phq8_pozitif, phq6_pozitif)]
  capraz[, `:=`(agirlikli_yuzde = 100 * agirlik / sum(agirlik), gosterilir = n >= 20)]
  setorder(capraz, -phq8_pozitif, -phq6_pozitif)
  kor <- data.table(cift = c("PHQ-2 toplamı ile PHQ-8 toplamı", "PHQ-2 toplamı ile PHQ-6 toplamı"),
                    agirlikli_pearson = c(agirlikli_kor(a$phq2, a$phq8, w), agirlikli_kor(a$phq2, a$phq8 - a$phq2, w)))
  kap_mi <- function(x) Reduce(`|`, lapply(kap3, function(cc) abs(x - cc) < 1e-9))
  fark8_k <- list(c("M1", "M0"), c("M2", "M1"), c("PHQ2", "M1"), c("PHQ2", "M0"))
  f8n <- rbindlist(lapply(fark8_k, function(k) fark_kur(eg_n, k[1], k[2])))
  f8b <- rbindlist(lapply(fark8_k, function(k) fark_kur(eg_b, k[1], k[2])))
  fark_phq8 <- ozetle(f8n[kap_mi(c), !"b"], f8b[kap_mi(c)], c("karsilastirma", "c"))[olcu == "fark", .(karsilastirma, c, tahmin, alt, ust, b_medyan)]
  kont <- fark_oz[karsilastirma == "M1 − M0" & abs(c - 0.20) < 1e-9 & olcu == "fark"]
  stopifnot(abs(fark_phq8[karsilastirma == "M1 − M0" & abs(c - 0.20) < 1e-9, tahmin] - kont$tahmin) < 1e-12, abs(fark_phq8[karsilastirma == "M1 − M0" & abs(c - 0.20) < 1e-9, alt] - kont$alt) < 1e-12)
  duyar <- rbind(egri_oz[olcu == "D" & strateji %in% c(st, "rastgele", "ideal") & kap_mi(c), .(sonuc = "PHQ-8 ≥ 10", strateji, c, duyarlilik = tahmin / (1000 * say$p))],
                 D[strateji %in% c(st, "rastgele", "ideal") & kap_mi(c), .(sonuc = "PHQ-6 ≥ 8", strateji, c, duyarlilik = tahmin / (1000 * p6))])
  fwrite(D, file.path(rev1_dizin$sonuc, "rd_D.csv"))
  fwrite(fark, file.path(rev1_dizin$sonuc, "rd_fark.csv"))
  fwrite(fark_phq8, file.path(rev1_dizin$sonuc, "rd_fark_phq8.csv"))
  fwrite(duyar, file.path(rev1_dizin$sonuc, "rd_duyarlilik.csv"))
  fwrite(rbind(auc_m[, .(karsilastirma = model, tahmin, alt, ust)], auc_f[, .(karsilastirma, tahmin, alt, ust)]), file.path(rev1_dizin$sonuc, "rd_auc.csv"))
  fwrite(capraz, file.path(rev1_dizin$sonuc, "rd_capraz_tablo.csv"))
  fwrite(kor, file.path(rev1_dizin$sonuc, "rd_korelasyon.csv"))
  rev1_log(sprintf("RD: PHQ-6 ≥ 8 ağırlıklı yaygınlık %.4f (PHQ-8 ≥ 10: %.4f); PHQ-2 AUC %.3f; M1 AUC %.3f", p6, say$p, auc_m[model == "PHQ2", tahmin], auc_m[model == "M1", tahmin]))
  list(p6 = p6, D = D, fark = fark, fark_phq8 = fark_phq8, duyarlilik = duyar, auc = auc_m, auc_fark = auc_f, capraz = capraz, kor = kor, n_pozitif6 = sum(y6))
}

rb_dondur <- function() {
  dosyalar <- c(M0 = tam_uydur("M0", 20261111L), M1 = tam_uydur("M1", 20261112L), M1F = tam_uydur("M1F", 20261114L, sutun = sag$M1F), M1V = tam_uydur("M1V", 20261115L, sutun = sag$M1V))
  hedef <- file.path(rev1_dizin$veri, "donuk")
  dir.create(hedef, showWarnings = FALSE, recursive = TRUE)
  tab <- rbindlist(lapply(names(dosyalar), function(m) {
    h <- file.path(hedef, paste0(m, ".rds"))
    if (!file.exists(h)) file.copy(dosyalar[[m]], h)
    s_kaynak <- sha256_dosya(dosyalar[[m]])
    s_hedef <- sha256_dosya(h)
    if (s_kaynak != s_hedef) stop("Dondurulmuş model önceki kayıttan farklı: ", m)
    tn <- attr(readRDS(h), "tani")
    cbind(data.table(model = m, dosya = sub(paste0(rev1_kok, "/"), "", h, fixed = TRUE), kaynak = basename(dosyalar[[m]]), sha256 = s_hedef, n_egitim = nrow(a),
                     yordayici = length(sag[[m]]), zaman = format(file.mtime(h), "%Y-%m-%d %H:%M:%S %Z")), tn[.N, .(rhat_max, ess_bulk_min, ess_tail_min, diverjans, ebfmi_min)])
  }))
  fwrite(tab, file.path(rev1_dizin$sonuc, "rb_donuk_modeller.csv"))
  rev1_log("RB: M0, M1, M1F ve M1V 2022 analiz çerçevesinin tamamında donduruldu (SHA-256 rb_donuk_modeller.csv); TSA 2025 verisi bu ana kadar okunmadı")
  tab
}

mas_karsitliklar <- list(c("MAS", "M0"), c("M2", "MAS"))

mas_kos <- function() {
  cv <- cv_isleri_kos(rev1_is_tanim("MAS"), etiket = "MAS (M0 + fiziksel aktivite ve sosyal destek; tekrar 1)")
  fwrite(cv$tani, file.path(rev1_dizin$denetim, "mas_cv_tanilari.csv"))
  skorlar <- list(M0 = skor$M0, M2 = skor$M2, MAS = skor_sutunu(cv$tahmin, "MAS"))
  tabakalar <- setNames(rep(list(a$kat_r1), 3), names(skorlar))
  kb <- kapasite_boot(skorlar, tabakalar, y, kap3, "mas")
  fark <- fark_ozeti(kb$egri, mas_karsitliklar)
  ab <- auc_boot(skorlar, y, "mas")
  auc_f <- auc_fark_ozeti(ab, mas_karsitliklar)
  auc_m <- data.table(model = "MAS", tahmin = ab$MAS[ab$b == 0], alt = alt(ab$MAS[ab$b > 0]), ust = ust(ab$MAS[ab$b > 0]))
  stopifnot(abs(ab$M2[ab$b == 0] - performans[model == "M2" & olcu == "AUC", tahmin]) < 1e-12)
  fwrite(fark, file.path(rev1_dizin$sonuc, "mas_fark.csv"))
  fwrite(rbind(auc_m[, .(karsilastirma = model, tahmin, alt, ust)], auc_f[, .(karsilastirma, tahmin, alt, ust)]), file.path(rev1_dizin$sonuc, "mas_auc.csv"))
  rev1_log(sprintf("MAS: MAS − M0 (0.20) = %.3f; M2 − MAS (0.20) = %.3f; ΔAUC MAS − M0 = %.3f; M2 − MAS = %.3f",
                   fark[karsilastirma == "MAS − M0" & abs(c - 0.2) < 1e-12, tahmin], fark[karsilastirma == "M2 − MAS" & abs(c - 0.2) < 1e-12, tahmin],
                   auc_f[karsilastirma == "MAS − M0", tahmin], auc_f[karsilastirma == "M2 − MAS", tahmin]))
  list(fark = fark, auc = auc_m, auc_fark = auc_f, tani = cv$tani, yordayici = sag$MAS)
}
