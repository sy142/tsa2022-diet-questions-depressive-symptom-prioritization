phq_maddeleri <- c("ZEVK_DUYMA", "BUNALIM", "UYKU_SORUN", "YORGUNLUK", "ISTAHSIZLIK", "DEGERSIZ_HISSETME", "KONSANTRASYON_PRB", "HUZURSUZLUK")
phq_puan_etiketleri <- c("Hic", "Bazi gunler", "Bir haftadan fazla", "Neredeyse her gun")
ruh_sagligi_degiskenleri <- c("SON12AY_PSIKOLOG", "SON12AY_PSIKOTERAPIST", "SON12AY_PSIKIYATRIST")
kronik_liste_2022 <- c("KRONIKHAST_ASTIM", "KRONIKHAST_KRONIKBRONSIT", "KRONIKHAST_ENFARKTUS", "KRONIKHAST_KORONERKALP", "KRONIKHAST_HPERTNSIYON", "KRONIKHAST_INMEFELC",
                       "KRONIKHAST_ARTHROSIS", "KRONIKHAST_BELBOLGE", "KRONIKHAST_BOYUNBOLGE", "KRONIKHAST_SEKERHAST", "KRONIKHAST_ALERJI", "KRONIKHAST_KARCIGERYETMZ",
                       "KRONIKHAST_IDRARKACIRMA", "KRONIKHAST_BOBREK", "KRONIKHAST_YKSEKKANLIPID", "KRONIKHAST_ALZHEIMER", "KRONIKHAST_COLYAK", "KRONIKHAST_DOWN",
                       "KRONIKHAST_OTIZM", "KRONIKHAST_DIGER")
egitim_kodlari <- c("6", "1", "2", "31", "32", "33", "4", "511", "512", "52", "53", "99")
egitim_duzeyleri <- c(1L, 1L, 1L, 2L, 2L, 2L, 3L, 4L, 4L, 4L, 4L, NA)
siklik_sirasi <- c("7", "3", "4", "5", "6")
yas_sinirlari <- c(17, 34, 49, 64, Inf)

agirlik_cevir <- function(x) as.numeric(gsub(",", ".", x, fixed = TRUE))

phq_puanla <- function(d, kmap, maddeler = phq_maddeleri, puan_etiket = phq_puan_etiketleri) {
  for (v in maddeler) {
    et <- kmap[[v]][[2]][match(d[[v]], kmap[[v]][[1]])]
    stopifnot(all(is.na(d[[v]]) | !is.na(et)))
    set(d, j = paste0("p_", v), value = match(et, puan_etiket) - 1L)
  }
  d[, phq8 := Reduce(`+`, .SD), .SDcols = paste0("p_", maddeler)]
  d[, phq2 := .SD[[1]] + .SD[[2]], .SDcols = paste0("p_", maddeler[1:2])]
  d[, phq_pos := as.integer(phq8 >= 10)]
  invisible(d)
}

uygunluk_isaretle <- function(d, mh = ruh_sagligi_degiskenleri) {
  d[, mh_temas := Reduce(`|`, lapply(.SD, function(x) x %in% "1")), .SDcols = mh]
  d[, mh_hepsi_hayir := Reduce(`&`, lapply(.SD, function(x) x %in% "2")), .SDcols = mh]
  d[, hekim := AILE_PRTS_HEK_HIZALMDRM %in% "3"]
  d[, uygun := yas >= 18 & hekim & !mh_temas]
  d[, uygun_hayir_tanimi := yas >= 18 & hekim & mh_hepsi_hayir]
  d[, gunluk_degil_ikisi := !(MEYVE_YEMESIKLIK %in% "7") & !(SEBZE_SALATA_YEMESIKLIK %in% "7")]
  invisible(d)
}

gelir_bantlari_kur <- function(bant, w, esikler = c(0.2, 0.4, 0.6, 0.8)) {
  ok <- !is.na(bant)
  gb <- data.table(b = as.integer(bant[ok]), ww = w[ok])[, .(n = .N, w = sum(ww)), keyby = .(bant = b)]
  gb[, `:=`(pay = w / sum(w), kum_pay = cumsum(w) / sum(w))]
  kesim <- vapply(esikler, function(t) gb$bant[which.min(abs(gb$kum_pay - t))], 0L)
  gb[, gelir5 := 1L + vapply(bant, function(b) sum(b > kesim), 0L)]
  list(gb = gb, kesim = kesim)
}

kronik_say_kur <- function(u, liste = kronik_liste_2022) {
  stopifnot(length(liste) == 20L, !anyDuplicated(liste), all(liste %in% names(u)))
  u[, kronik_n := Reduce(`+`, lapply(.SD, function(x) as.integer(x %in% "1"))), .SDcols = liste]
  u[, kronik := factor(pmin(kronik_n, 3L), levels = 0:3)]
  invisible(u)
}

yas_grubu_kur <- function(yas) factor(cut(yas, yas_sinirlari, labels = FALSE), levels = 1:4)

ongorucu_kur <- function(u, gb, kronik_liste = kronik_liste_2022) {
  u[, yas_g := yas_grubu_kur(yas)]
  u[, cins := factor(CINSIYET, levels = c("1", "2"))]
  stopifnot(all(u$EGITIM %in% egitim_kodlari))
  u[, egitim := factor(egitim_duzeyleri[match(EGITIM, egitim_kodlari)], levels = 1:4)]
  u[, gelir5 := factor(gb$gelir5[match(as.integer(HANE_GELIR_GRUP), gb$bant)], levels = 1:5)]
  kronik_say_kur(u, kronik_liste)
  u[, meyve := factor(MEYVE_YEMESIKLIK, levels = siklik_sirasi)]
  u[, sebze := factor(SEBZE_SALATA_YEMESIKLIK, levels = siklik_sirasi)]
  invisible(u)
}
