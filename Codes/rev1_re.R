hane_tipi_asgari <- c("1" = 1L, "21" = 2L, "221" = 3L, "222" = 3L, "2311" = 2L, "2312" = 2L, "2321" = 2L, "2322" = 2L, "3" = 3L, "4" = 2L)
gelir_bant_degeri_kural <- "bant orta noktası; en üst açık bant için alt sınır × 1.5 (Revizyon_1_Life1.md §5)"

gelir_bant_degeri <- function(kmap) {
  et <- kmap$HANE_GELIR_GRUP[[2]]
  alt_s <- as.numeric(gsub(" - .*| TL|\\+", "", et))
  ust_s <- suppressWarnings(as.numeric(gsub(".* - | TL", "", et)))
  acik <- grepl("\\+", et)
  data.table(bant = as.integer(kmap$HANE_GELIR_GRUP[[1]]), etiket = et, alt = alt_s, ust = fifelse(acik, NA_real_, ust_s), acik_uclu = acik,
             deger = fifelse(acik, 1.5 * alt_s, (alt_s + ust_s) / 2))
}

hane_kaydi <- function() {
  hh_ana <- unique(a$hh)
  r <- d[hane %in% hh_ana, .(hane, FERTNO = as.integer(FERTNO), yas, FERTNO_ES, FERTNO_ANNE, FERTNO_BABA, HANEHALKI_TIP)]
  r[, .(
    n_gozlenen = .N,
    yas_14_ustu = sum(yas >= 14),
    yas_14_alti = sum(yas < 14),
    bilinen_eksik = {
      gozlenen <- FERTNO
      ref <- suppressWarnings(as.integer(c(FERTNO_ES, FERTNO_ANNE, FERTNO_BABA)))
      ref <- ref[!is.na(ref) & ref != 99L]
      length(union(setdiff(seq_len(max(gozlenen)), gozlenen), setdiff(ref, gozlenen)))
    },
    tip = { tt <- HANEHALKI_TIP[!is.na(HANEHALKI_TIP) & nzchar(HANEHALKI_TIP)]; if (length(tt)) tt[1] else NA_character_ }
  ), by = .(hh = hane)][, `:=`(tip_asgari = unname(hane_tipi_asgari[tip]))][
    , durum := fcase(!is.na(tip_asgari) & tip_asgari > n_gozlenen + bilinen_eksik, "b",
                     bilinen_eksik > 0L, "a",
                     default = "tam")][
    , eksik_sayi := fcase(durum == "b", tip_asgari - n_gozlenen, durum == "a", bilinen_eksik, default = 0L)][]
}

re_etkilenen_pay <- function(hk) {
  x <- merge(a[, .(id, hh, w)], hk[, .(hh, durum, eksik_sayi, tip_yok = is.na(tip))], by = "hh")
  tab <- rbind(
    x[, .(durum = "hepsi", n = .N, agirlikli_yuzde = 100), ],
    x[, .(n = .N, agirlik = sum(w)), by = durum][, .(durum, n, agirlikli_yuzde = 100 * agirlik / x[, sum(w)])],
    x[durum == "a" & tip_yok == TRUE, .(durum = "a, hane tipi kayıtsız", n = .N, agirlikli_yuzde = 100 * sum(w) / x[, sum(w)])],
    x[durum != "tam", .(durum = "eksik fert kaydı (a + b)", n = .N, agirlikli_yuzde = 100 * sum(w) / x[, sum(w)])])
  tab[, yuzde_agirliksiz := 100 * n / nrow(x)]
  tab[, gosterilir := n >= 20]
  hane_tab <- hk[, .(hane = .N), keyby = .(durum, eksik_sayi)]
  hane_tab[, kova := kucuk_hucre_kovasi(hane), by = durum]
  hane_tab <- hane_tab[, .(eksik_sayi = if (.N == 1L) as.character(eksik_sayi) else paste0(min(eksik_sayi), "–", max(eksik_sayi)), hane = sum(hane)), by = .(durum, kova)][, kova := NULL][]
  stopifnot(all(hane_tab$hane >= 20))
  list(kisi = tab, hane = hane_tab)
}

esdeger_gelir_kur <- function(hk, bilinmeyen_agirlik) {
  bd <- gelir_bant_degeri(kmap)
  x <- merge(a[, .(id, hh, w, gelir_bant)], hk, by = "hh")
  x[, olcek := 1 + 0.5 * (yas_14_ustu - 1L) + 0.3 * yas_14_alti + bilinmeyen_agirlik * eksik_sayi]
  stopifnot(all(x$yas_14_ustu >= 1L))
  x[, gelir_tl := bd$deger[match(gelir_bant, bd$bant)]]
  x[, esdeger := gelir_tl / olcek]
  kesim <- wq(x$esdeger, x$w, c(0.2, 0.4, 0.6, 0.8))
  x[, gelir5e := findInterval(esdeger, kesim, left.open = TRUE) + 1L]
  list(veri = x[match(a$id, id)], kesim = kesim)
}

re_kos <- function() {
  hk <- hane_kaydi()
  ep <- re_etkilenen_pay(hk)
  fwrite(ep$kisi, file.path(rev1_dizin$sonuc, "re_etkilenen_pay.csv"))
  fwrite(ep$hane, file.path(rev1_dizin$denetim, "re_hane_durumlari.csv"))
  fwrite(gelir_bant_degeri(kmap), file.path(rev1_dizin$denetim, "re_bant_degerleri.csv"))
  senaryolar <- c("0.5" = 0.5, "0.3" = 0.3)
  sonuc <- lapply(names(senaryolar), function(sn) {
    ek <- esdeger_gelir_kur(hk, senaryolar[[sn]])
    ex <- ek$veri
    pay <- ex[, .(agirlik = sum(w), n = .N), keyby = gelir5e][, agirlikli_yuzde := 100 * agirlik / sum(agirlik)]
    capraz <- data.table(eski = as.integer(as.character(a$gelir5)), yeni = ex$gelir5e, w = a$w)[, .(n = .N, agirlik = sum(w)), keyby = .(eski, yeni)]
    capraz[, agirlikli_yuzde := 100 * agirlik / sum(agirlik)]
    ayni_komsu <- capraz[, sum(agirlik[abs(eski - yeni) <= 1]) / sum(agirlik)]
    ayni <- capraz[, sum(agirlik[eski == yeni]) / sum(agirlik)]
    a_s <- copy(a)
    a_s[, gelir5 := factor(ex$gelir5e, levels = 1:5)]
    X_s <- tasarim_kur(a_s, yas_dugum, yas_sinir)
    for (k in blok$gel) set(a_s, j = k, value = X_s[, k])
    anahtar <- paste0("re", sub("\\.", "", sn), substr(rlang::hash(list(as.matrix(a_s[, colnames(X), with = FALSE]), a_s$phq_pos, a_s$w, a_s$hh, a_s$kat_r1, sag[c("M0", "M1")], deparse(prior_kur))), 1, 6))
    ortam <- cv_ortami(a_s, anahtar, file.path(rev1_onbellek, "cv_re"))
    cv <- cv_isleri_kos(rbind(is_tanim("M0", "ana", 1L, "M0"), is_tanim("M1", "ana", 1L, "M1")), ortam = ortam, etiket = paste("RE senaryo", sn))
    skorlar <- list(M0 = skor_sutunu(cv$tahmin, "M0"), M1 = skor_sutunu(cv$tahmin, "M1"))
    kb <- kapasite_boot(skorlar, list(M0 = a$kat_r1, M1 = a$kat_r1), y, kap3, paste0("re_", sn))
    fark <- fark_ozeti(kb$egri, list(c("M1", "M0")))
    D <- kb$egri[, .(tahmin = D[b == 0], alt = alt(D[b > 0]), ust = ust(D[b > 0]), b_medyan = median(D[b > 0])), by = .(strateji, c)]
    uzaklik <- data.table(fark = pmin(pmax(ex$gelir5e - as.integer(as.character(a$gelir5)), -2L), 2L), w = a$w)[, .(n = .N, agirlik = sum(w)), keyby = fark]
    uzaklik[, `:=`(agirlikli_yuzde = 100 * agirlik / sum(agirlik), fark = gsub("-", "−", fcase(fark == -2L, "≤ -2", fark == 2L, "≥ 2", default = as.character(fark)), fixed = TRUE))]
    stopifnot(all(uzaklik$n >= 20))
    fwrite(uzaklik, file.path(rev1_dizin$denetim, sprintf("re_besli_kaymasi_senaryo_%s.csv", sn)))
    fwrite(cv$tani, file.path(rev1_dizin$denetim, sprintf("re_cv_tanilari_senaryo_%s.csv", sn)))
    rev1_log(sprintf("RE senaryo %s: Δ(0.20) = %.3f (%.3f, %.3f); eşdeğer beşli ile eski grup aynı %.1f%%, aynı ya da komşu %.1f%%",
                     sn, fark[abs(c - 0.2) < 1e-12, tahmin], fark[abs(c - 0.2) < 1e-12, alt], fark[abs(c - 0.2) < 1e-12, ust], 100 * ayni, 100 * ayni_komsu))
    list(senaryo = sn, bilinmeyen_agirlik = senaryolar[[sn]], kesim = ek$kesim, pay = pay, D = D, fark = fark, ayni = ayni, ayni_komsu = ayni_komsu, tani = cv$tani)
  })
  names(sonuc) <- names(senaryolar)
  fark_tum <- rbindlist(lapply(sonuc, function(s) s$fark[, senaryo := s$senaryo]))
  fwrite(fark_tum, file.path(rev1_dizin$sonuc, "re_fark.csv"))
  fwrite(rbindlist(lapply(sonuc, function(s) s$D[, senaryo := s$senaryo])), file.path(rev1_dizin$sonuc, "re_D.csv"))
  fwrite(rbindlist(lapply(sonuc, function(s) s$pay[, .(senaryo = s$senaryo, gelir5e, agirlikli_yuzde)])), file.path(rev1_dizin$sonuc, "re_besli_paylari.csv"))
  bd <- gelir_bant_degeri(kmap)
  acik <- bd[acik_uclu == TRUE]
  ust_bant <- list(bant = acik$bant, alt_sinir = acik$alt, deger = acik$deger, agirlikli_yuzde = 100 * a[gelir_bant == acik$bant, sum(w)] / sum(a$w),
                   kesim80_esit_deger_bolu_3 = all(vapply(sonuc, function(s) abs(s$kesim[4] - acik$deger / 3) < 1e-9, NA)))
  rev1_log(sprintf("RE: açık üst bant ağırlıklı payı %.1f%%; %%80 kesimi = bant değeri / 3: %s", ust_bant$agirlikli_yuzde, ust_bant$kesim80_esit_deger_bolu_3))
  list(etkilenen = ep, senaryolar = sonuc, ust_bant = ust_bant, kural = gelir_bant_degeri_kural)
}
