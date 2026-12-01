source("Codes/tasarim.R", encoding = "UTF-8")
rb_dizin <- file.path(rev1_dizin$veri, "rb")
dir.create(rb_dizin, showWarnings = FALSE, recursive = TRUE)
rb_csv_yolu <- function() normalizePath(Sys.getenv("LIFE1_TSA2025_CSV", file.path(rev1_kok, "R_Data ve Python Data", "TSA2025_MIKROVERI.csv")), winslash = "/", mustWork = TRUE)
rb_modeller <- c("M0", "M1", "M1F", "M1V")
rb_karsitliklar <- list(c("M1", "M0"), c("M1F", "M0"), c("M1V", "M0"), c("rastgele", "M0"))
rb_B <- 2000L
rb_boot_tohum <- 20261202L
rb_isci <- as.integer(Sys.getenv("LIFE1_RB_ISCI", "2"))
rb_kilit_dosya <- file.path(rb_dizin, "esleme_kilidi.json")
rb_cerceve_dosya <- file.path(rb_dizin, "analiz_cercevesi_2025.rds")
rb_esleme_dosya <- file.path(rev1_dizin$sonuc, "rb_esleme_tablosu.csv")
rb_sonuc_dosya <- file.path(rb_dizin, "rb_sonuc.rds")
rb_egitim_2025 <- c("6" = "6", "1" = "1", "2" = "2", "3" = "31", "41" = "4", "42" = "4", "511" = "511", "512" = "512", "52" = "52", "53" = "53", "99" = "99")
rb_kronik_disi <- c("KRONIKHAST_DEPRESYON", "KRONIKHAST_MADDEKUL", "KRONIKHAST_KANSER")
rb_ongoruculer <- c("yas_g", "cins", "egitim", "gelir5", "kronik", "meyve", "sebze")
rb_duzey_et <- list(yas_g = c("1" = "18–34", "2" = "35–49", "3" = "50–64", "4" = "≥ 65"), cins = c("1" = "Erkek", "2" = "Kadın"),
                    egitim = c("1" = "İlkokul ya da altı", "2" = "Ortaokul ya da dengi", "3" = "Lise ya da dengi", "4" = "Yükseköğretim"),
                    gelir5 = c("1" = "1 (en düşük)", "2" = "2", "3" = "3", "4" = "4", "5" = "5 (en yüksek)"), kronik = c("0" = "0", "1" = "1", "2" = "2", "3" = "3 ya da daha çok"),
                    meyve = c("7" = "Günde en az bir kez", "3" = "Haftada 4–6 kez", "4" = "Haftada 1–3 kez", "5" = "Haftada birden az", "6" = "Hiç"),
                    sebze = c("7" = "Günde en az bir kez", "3" = "Haftada 4–6 kez", "4" = "Haftada 1–3 kez", "5" = "Haftada birden az", "6" = "Hiç"))

rb_ham_oku <- function() {
  rds <- file.path(rb_dizin, "tsa2025.rds")
  rb_csv <- rb_csv_yolu()
  md5 <- unname(tools::md5sum(rb_csv))
  if (!file.exists(rds)) {
    ham <- as.data.table(readr::read_delim(rb_csv, delim = ";", col_types = readr::cols(.default = readr::col_character()), na = c("", "NA"),
                                           locale = readr::locale(encoding = "UTF-8"), show_col_types = FALSE, progress = FALSE))
    saveRDS(ham, rds)
    writeLines(md5, file.path(rb_dizin, "tsa2025_md5.txt"))
    rm(ham)
  }
  if (!identical(readLines(file.path(rb_dizin, "tsa2025_md5.txt")), md5)) stop("TSA 2025 CSV'si önbellekteki okumadan sonra değişti")
  list(d = readRDS(rds), md5 = md5)
}

rb_soru <- function(vlab, v) trimws(sub("Sayin \\$AD_SOYAD\\$ ", "", vlab[[v]], fixed = FALSE))

rb_esleme_tablosu <- function(vlab, kesim, gb) {
  kat_gelir <- sprintf("20 bant; 2025 uygun nüfusunda ağırlıklı %%20, %%40, %%60, %%80'e en yakın bant sonları %s → 5 göreli grup", paste(kesim, collapse = ", "))
  data.table(
    rol = c("Uygunluk", "Uygunluk", "Uygunluk", "Uygunluk", "Uygunluk", rep("Sonuç (PHQ-8)", 8), "M0", "M0", "M0", "M0", "M0", "M1", "M1", "Ağırlık", "Küme"),
    degisken_2022 = c("YAS", "AILE_PRTS_HEK_HIZALMDRM", "SON12AY_PSIKOLOG", "SON12AY_PSIKOTERAPIST", "SON12AY_PSIKIYATRIST", phq_maddeleri,
                      "YAS", "CINSIYET", "EGITIM", "HANE_GELIR_GRUP", "KRONIKHAST_ (20 ad)", "MEYVE_YEMESIKLIK", "SEBZE_SALATA_YEMESIKLIK", "FERTFAKTOR", "hane"),
    degisken_2025 = c("YAS", "AILE_PRTS_HEK_HIZALMDRM", "SON12AY_PSIKOLOG", "SON12AY_PSIKOTERAPIST", "SON12AY_PSIKIYATRIST", phq_maddeleri,
                      "YAS", "CINSIYET", "EGITIM", "HANE_GELIR_GRUP", "KRONIKHAST_ (aynı 20 ad)", "MEYVE_YEMESIKLIK", "SEBZE_SALATA_YEMESIKLIK", "FERTFAKTOR", "HANE"),
    soru_2022 = c(rb_soru(vlab, "YAS"), rb_soru(vlab, "AILE_PRTS_HEK_HIZALMDRM"), rb_soru(vlab, "SON12AY_PSIKOLOG"), rb_soru(vlab, "SON12AY_PSIKOTERAPIST"),
                  rb_soru(vlab, "SON12AY_PSIKIYATRIST"), vapply(phq_maddeleri, function(v) rb_soru(vlab, v), ""), rb_soru(vlab, "YAS"), rb_soru(vlab, "CINSIYET"),
                  rb_soru(vlab, "EGITIM"), rb_soru(vlab, "HANE_GELIR_GRUP"), "6.A–6.Y. Son 12 ay içerisinde ... yaşadınız mı? (DEPRESYON 6.O ve MADDEKUL sayılmaz; DIGER 6.Y)", rb_soru(vlab, "MEYVE_YEMESIKLIK"),
                  rb_soru(vlab, "SEBZE_SALATA_YEMESIKLIK"), rb_soru(vlab, "FERTFAKTOR"), "Hane sıra no"),
    soru_2025 = c("Görüşülen kişinin yaşı", "49. Kendiniz için, PRATİSYEN HEKİMDEN VEYA AİLE HEKİMİNDEN en son ne zaman hizmet aldınız?",
                  "53.4. Son 12 ay içerisinde kendiniz için PSİKOLOĞA gittiniz mi?", "53.5. Son 12 ay içerisinde kendiniz için PSİKOTERAPİSTE gittiniz mi?",
                  "53.6. Son 12 ay içerisinde kendiniz için PSİKİYATRİSTE gittiniz mi?",
                  "13.1. Son 2 hafta içinde ne sıklıkta birşeyler yaparken daha az ilgi duydunuz ve daha az keyif aldınız?",
                  "13.2. Son 2 hafta içinde ne sıklıkta üzgün, depresif veya umutsuz hissettiniz?",
                  "13.3. Son 2 hafta içinde ne sıklıkta uykuya dalmak, uyumakta zorluk çekmek veya çok fazla uyumak durumlarını yaşadınız?",
                  "13.4. Son 2 hafta içinde ne sıklıkta yorgun veya düşük enerjili hissettiniz?", "13.5. Son 2 hafta içinde ne sıklıkta iştahsızlık veya aşırı yeme durumunu yaşadınız?",
                  "13.6. Son 2 hafta içinde ne sıklıkta kendinizi değersiz ve kötü hissettiniz?", "13.7. Son 2 hafta içinde ne sıklıkta gazete okumak veya televizyon seyretmek gibi faaliyetlerde dikkatinizi toplamakta güçlük çektiniz?", "13.8. Son 2 hafta içinde ne sıklıkta başkalarının fark edeceği derecede ağır hareket etmek, konuşmak veya huzursuz/fazla hareket etmek durumlarını yaşadınız?",
                  "Görüşülen kişinin yaşı", "3. Cinsiyetiniz nedir?", "16. En son tamamladığınız okul/eğitim seviyesi nedir?",
                  "33. Hanenizin ortalama aylık net geliri aşağıdaki gelir gruplarından hangisinde yer almaktadır?",
                  "6.A–6.Z. Son 12 ay içerisinde ... yaşadınız mı? (6.Y KANSER 2025'te yeni; DIGER 6.Z)",
                  "85. Ne sıklıkta MEYVE yersiniz? (meyve suyu hariç)", "87. Ne sıklıkta SEBZE YA DA SALATA yersiniz (patates hariç)? (sebze suyu ve çorbaları hariç)",
                  "Anket yapılan fert için hesaplanan ağırlık değeri", "Hane sıra no"),
    kategoriler = c("Tam yaş", "3 = 12 aydan az süre önce; 5 = 12 ay ve daha uzun süre önce; 15 = hiçbir zaman (iki yılda aynı)", "1 = Evet; 2 = Hayır (iki yılda aynı)",
                    "1 = Evet; 2 = Hayır (iki yılda aynı)", "1 = Evet; 2 = Hayır (iki yılda aynı)",
                    rep("6 = Hiç; 16 = Bazı günler; 17 = Bir haftadan fazla; 18 = Neredeyse her gün (iki yılda aynı)", 8),
                    "Tam yaş", "1 = Erkek; 2 = Kadın (iki yılda aynı)",
                    "2022: 6, 1, 2, 31, 32, 33 (ilköğretim), 4 (genel ya da mesleki lise), 511, 512, 52, 53, 99; 2025: 6, 1, 2, 3 (genel ya da mesleki ortaokul), 41 (genel lise), 42 (mesleki lise), 511, 512, 52, 53, 99",
                    "2022: 1 = 0–1646 TL … 20 = 14813+ TL; 2025: 1 = 0–16900 TL … 20 = 166801+ TL (bant sınırları yıla göre farklı)",
                    "1 = Evet; 2 = Hayır (iki yılda aynı)", "7 = Günde en az bir kez; 3 = Haftada 4–6; 4 = Haftada 1–3; 5 = Haftada birden az; 6 = Hiç (iki yılda aynı)",
                    "7 = Günde en az bir kez; 3 = Haftada 4–6; 4 = Haftada 1–3; 5 = Haftada birden az; 6 = Hiç (iki yılda aynı)", "Sürekli (2025'te ondalık nokta, 2022'de virgül)", "Kimlik"),
    yeniden_kodlama = c("Yok; ≥ 18 uygunluk, analizde 18–34, 35–49, 50–64, ≥ 65", "Yok; uygunluk = 3", "Yok; herhangi biri 1 ise dışlanır", "Yok; herhangi biri 1 ise dışlanır",
                        "Yok; herhangi biri 1 ise dışlanır", rep("Yok; 0–3 puan, toplam ≥ 10 pozitif", 8), "Yok", "Yok",
                        "Düzey 1 = 6, 1, 2 (iki yılda aynı); düzey 2 = 2022 31, 32, 33 ↔ 2025 3; düzey 3 = 2022 4 ↔ 2025 41, 42; düzey 4 = 511, 512, 52, 53 (iki yılda aynı). 2025'te ayrı ilköğretim kodu yok; 8 yıllık ilköğretim mezunlarının 3'te (ortaokul düzeyi) kodlandığı varsayıldı",
                        kat_gelir, "Yok; 20 hastalıkta Evet sayısı, 0, 1, 2, ≥ 3. KANSER, DEPRESYON ve MADDEKUL sayıma girmez", "Yok", "Yok", "Yok; 2022'deki rolüyle (eğitim ağırlıksız, seçim ve ölçüler ağırlıklı)",
                        "Yok; bootstrap kümesi"),
    bilinmiyor = c("Eksik yok", "Eksik yok", "Eksik yok", "Eksik yok", "Eksik yok", rep("Herhangi bir madde eksikse dışlanır (iki yılda da eksik yok)", 8), "Eksik yok", "Eksik yok",
                   "99 (Bilinmeyen) ya da boş eksik sayılır ve dışlanır (2025 uygun grubunda 0)", "Eksik bant dışlanır (2025 uygun grubunda 0)", "Eksik yok", "Eksik yok", "Eksik yok",
                   "Eksik yok", "Eksik yok"),
    durum = c(rep("Aynı", 5), rep("Aynı içerik; gövde ifadesi 'ne sıklıkla rahatsız etti' yerine 'ne sıklıkta ... yaşadınız/hissettiniz'", 8), "Aynı", "Aynı",
              "Yeniden kodlama (aynı içerik, farklı kod)", "Yeniden kodlama (aynı kural, 2025 dağılımında yeniden kuruldu)", "Aynı 20 ad; 2025'te ek KANSER dışarıda",
              "Aynı", "Aynı", "Aynı rol", "Aynı rol"))
}

rb_kod_denetimi <- function(d18, kmap) {
  kodlu <- c("CINSIYET", "HANE_GELIR_GRUP", phq_maddeleri, "AILE_PRTS_HEK_HIZALMDRM", ruh_sagligi_degiskenleri, kronik_liste_2022, "MEYVE_YEMESIKLIK", "SEBZE_SALATA_YEMESIKLIK")
  tab <- rbindlist(lapply(c(kodlu, "EGITIM"), function(v) {
    kod25 <- sort(unique(na.omit(d18[[v]])))
    beklenen <- if (v == "EGITIM") names(rb_egitim_2025) else kmap[[v]][[1]]
    data.table(degisken = v, kodlar_2025 = paste(kod25, collapse = ", "), kodlar_2022 = paste(kmap[[v]][[1]], collapse = ", "), eksik_18 = sum(is.na(d18[[v]])),
               beklenmeyen = paste(setdiff(kod25, beklenen), collapse = ", "))
  }))
  if (any(nzchar(tab$beklenmeyen))) {
    print(tab[nzchar(beklenmeyen)])
    stop("RB: 2025'te 2022 sözlüğünde ya da eğitim yeniden kodlamasında olmayan kod var; eşleme durduruldu")
  }
  tab
}

rb_dagilim <- function(x, yil) {
  rbindlist(lapply(rb_ongoruculer, function(vv) {
    o <- x[, .(n = .N, w = sum(w)), keyby = .(duzey = as.character(get(vv)))]
    o[, `:=`(degisken = vv, agirlikli_yuzde = 100 * w / sum(w), yil = yil)]
    o[, .(degisken, duzey, yil, n, agirlikli_yuzde)]
  }))
}

rb_esle <- function() {
  t0 <- Sys.time()
  if (file.exists(rb_kilit_dosya)) stop("RB eşlemesi zaten kilitli (", rb_kilit_dosya, "); yeniden kurmak için rb/ klasörü boşaltılmalı")
  rev1_log("RB eşleme başladı: TSA 2025 mikroverisi okunuyor; performans hesabı bu adımda yapılmaz")
  oku <- rb_ham_oku()
  d <- oku$d
  sozluk <- readRDS(file.path(rev1_kok, "R_Data ve Python Data", "kodlama_sozlugu_kmap_vlab.rds"))
  kmap <- sozluk$kmap
  gerekli <- c("HANE", "FERTNO", "FERTFAKTOR", "YAS", "CINSIYET", "EGITIM", "HANE_GELIR_GRUP", phq_maddeleri, "AILE_PRTS_HEK_HIZALMDRM", ruh_sagligi_degiskenleri, kronik_liste_2022,
               "MEYVE_YEMESIKLIK", "SEBZE_SALATA_YEMESIKLIK")
  if (length(setdiff(gerekli, names(d)))) stop("RB: 2025 verisinde eksik değişken: ", paste(setdiff(gerekli, names(d)), collapse = ", "))
  kronik_25 <- grep("^KRONIKHAST_", names(d), value = TRUE)
  stopifnot(length(kronik_liste_2022) == 20L, setequal(setdiff(kronik_25, rb_kronik_disi), kronik_liste_2022), all(kronik_liste_2022 %in% kronik_25))
  d[, w := agirlik_cevir(FERTFAKTOR)]
  d[, yas := as.integer(YAS)]
  d[, hh := HANE]
  d[, id := paste(HANE, FERTNO, sep = "_")]
  stopifnot(!anyNA(d$w), all(d$w > 0), !anyNA(d$yas), !anyDuplicated(d$id), !anyNA(d$hh))
  kod_tab <- rb_kod_denetimi(d[yas >= 18], kmap)
  phq_puanla(d, kmap)
  stopifnot(identical(kmap$ZEVK_DUYMA[[1]][match(phq_puan_etiketleri, kmap$ZEVK_DUYMA[[2]])], c("6", "16", "17", "18")))
  uygunluk_isaretle(d)
  akis <- list(ham = nrow(d), yetiskin = d[, sum(yas >= 18)], hekim_temasi = d[yas >= 18, sum(hekim)], uzman_temasi_dislanan = d[yas >= 18 & hekim == TRUE, sum(mh_temas)],
               uygun = d[, sum(uygun)], phq_eksik_uygun = d[uygun == TRUE, sum(is.na(phq8))])
  u <- d[uygun == TRUE]
  u[, EGITIM_2025 := EGITIM]
  u[, EGITIM := unname(rb_egitim_2025[EGITIM_2025])]
  u[is.na(EGITIM_2025), EGITIM := "99"]
  stopifnot(!anyNA(u$EGITIM))
  gk <- gelir_bantlari_kur(u$HANE_GELIR_GRUP, u$w)
  ongorucu_kur(u, gk$gb)
  u[, tam := complete.cases(.SD), .SDcols = c(rb_ongoruculer, "phq_pos", "w")]
  akis$dusen_eksik <- u[, sum(!tam)]
  v <- u[tam == TRUE]
  akis$analiz <- nrow(v)
  akis$analiz_hane <- uniqueN(v$hh)
  akis$analiz_pozitif <- sum(v$phq_pos)
  X <- tasarim_kur(v[, rb_ongoruculer, with = FALSE])
  stopifnot(all(unlist(sag[rb_modeller]) %in% colnames(X)), !anyNA(X))
  v <- cbind(v[, .(id, hh, w, phq_pos, phq8, yas, yas_g, cins, egitim, gelir5, kronik, kronik_n, meyve, sebze, EGITIM_2025, gelir_bant = as.integer(HANE_GELIR_GRUP))], as.data.table(X))
  p25 <- v[, sum(w * phq_pos) / sum(w)]
  gelir <- gk$gb[, .(n = sum(n), agirlikli_yuzde = 100 * sum(w) / sum(gk$gb$w), bantlar = if (min(bant) == max(bant)) as.character(min(bant)) else paste0(min(bant), "–", max(bant))), keyby = gelir5]
  a22 <- a[, c(rb_ongoruculer, "w", "phq_pos", "hh"), with = FALSE]
  dg <- rbind(rb_dagilim(a22, 2022L), rb_dagilim(v, 2025L))
  dg <- dcast(dg, degisken + duzey ~ yil, value.var = c("n", "agirlikli_yuzde"))
  dg[, sira := match(degisken, rb_ongoruculer) * 100 + mapply(function(vv, dz) match(dz, tasarim_duzeyleri[[vv]]), degisken, duzey)]
  setorder(dg, sira)
  dg[, etiket := mapply(function(vv, dz) rb_duzey_et[[vv]][[dz]], degisken, duzey)]
  dg[, fark_puan := agirlikli_yuzde_2025 - agirlikli_yuzde_2022]
  maske <- dg[, n_2022 < 20 | n_2025 < 20]
  dg[maske, `:=`(agirlikli_yuzde_2022 = NA_real_, agirlikli_yuzde_2025 = NA_real_, fark_puan = NA_real_)]
  dg[n_2022 < 20, n_2022 := NA_integer_]
  dg[n_2025 < 20, n_2025 := NA_integer_]
  ozet <- data.table(buyukluk = c("Uygun ve tam veri, kişi", "Hane", "PHQ-8 ≥ 10, kişi", "PHQ-8 ≥ 10, ağırlıklı yüzde"),
                     y2022 = c(nrow(a), uniqueN(a$hh), sum(a$phq_pos), 100 * say$p), y2025 = c(nrow(v), uniqueN(v$hh), sum(v$phq_pos), 100 * p25))
  esleme <- rb_esleme_tablosu(sozluk$vlab, gk$kesim, gk$gb)
  saveRDS(list(v = v, kesim = gk$kesim, gb = gk$gb, akis = akis, kod = kod_tab, csv_md5 = oku$md5), rb_cerceve_dosya)
  fwrite(esleme, rb_esleme_dosya, bom = TRUE)
  fwrite(dg[, .(degisken, duzey, etiket, n_2022, agirlikli_yuzde_2022, n_2025, agirlikli_yuzde_2025, fark_puan)], file.path(rb_dizin, "dagilim_2022_2025.csv"), bom = TRUE)
  fwrite(gelir, file.path(rb_dizin, "gelir_gruplari_2025.csv"), bom = TRUE)
  fwrite(kod_tab, file.path(rb_dizin, "kod_denetimi_2025.csv"), bom = TRUE)
  fwrite(ozet, file.path(rb_dizin, "orneklem_ozeti_2022_2025.csv"), bom = TRUE)
  kilit <- list(zaman = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), esleme_sha256 = sha256_dosya(rb_esleme_dosya), cerceve_sha256 = sha256_dosya(rb_cerceve_dosya),
                csv_md5 = oku$md5, n = nrow(v), hane = uniqueN(v$hh), pozitif = sum(v$phq_pos), yayginlik = p25, gelir_kesim = gk$kesim, akis = akis)
  jsonlite::write_json(kilit, rb_kilit_dosya, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  rev1_log(sprintf("RB eşleme kilitlendi (performans hesaplanmadı): uygun ve tam veri n = %d, hane %d, PHQ-8 ≥ 10 kişi %d, ağırlıklı yaygınlık %.4f; gelir kesimleri %s; eşleme tablosu SHA-256 %s; %.1f dk",
                   nrow(v), uniqueN(v$hh), sum(v$phq_pos), p25, paste(gk$kesim, collapse = ", "), kilit$esleme_sha256, as.numeric(difftime(Sys.time(), t0, units = "mins"))))
  invisible(kilit)
}

rb_tahmin <- function(fit, sutun, v, parca = 2000L) {
  dm <- as_draws_matrix(as_draws_array(fit, variable = c("b_Intercept", paste0("b_", sutun))))
  B <- dm[, paste0("b_", sutun), drop = FALSE]
  b0 <- as.numeric(dm[, "b_Intercept"])
  Xt <- as.matrix(v[, sutun, with = FALSE])
  unlist(lapply(split(seq_len(nrow(Xt)), ceiling(seq_len(nrow(Xt)) / parca)), function(i) colMeans(plogis(B %*% t(Xt[i, , drop = FALSE]) + b0))), use.names = FALSE)
}

rb_olc <- function(Wm, b_ad, skor, y, kap, modeller) {
  top <- colSums(Wm)
  WY <- Wm * y
  poz <- colSums(WY)
  egri <- rbindlist(lapply(modeller, function(m) {
    fl <- secim_kesri(skor[[m]], Wm, kap)
    rbindlist(lapply(seq_along(kap), function(k) data.table(b = b_ad, strateji = m, c = kap[k], yakalanan = colSums(fl[[k]] * WY), secilen = colSums(fl[[k]] * Wm))))
  }))
  auc <- rbindlist(lapply(modeller, function(m) data.table(b = b_ad, model = m, AUC = auc_agirlikli(skor[[m]], y, Wm))))
  kal <- rbindlist(lapply(modeller, function(m) rbindlist(lapply(seq_along(b_ad), function(k) {
    i <- Wm[, k] > 0
    as.data.table(as.list(kal_f(skor[[m]][i], y[i], Wm[i, k])))[, `:=`(b = b_ad[k], model = m)]
  }))))
  list(egri = egri, auc = auc, kal = kal, toplam = data.table(b = b_ad, toplam = top, pozitif = poz))
}

rb_egri_tam <- function(o, kap) {
  tp <- o$toplam[, .(b, toplam, pozitif, p = pozitif / toplam)]
  eg <- merge(o$egri, tp, by = "b")
  eg[, `:=`(D = 1000 * yakalanan / toplam, Sens = yakalanan / pozitif, PPV = yakalanan / secilen)]
  ek <- CJ(b = tp$b, c = kap)[tp, on = "b"]
  rbind(eg[, .(b, strateji, c, D, Sens, PPV)], ek[, .(b, strateji = "rastgele", c, D = 1000 * c * p, Sens = c, PPV = p)])
}

rb_ozet <- function(n, bdt, by, olc) {
  uz_n <- melt(n, id.vars = by, measure.vars = olc, variable.name = "olcu", value.name = "tahmin")
  uz_b <- melt(bdt, id.vars = c("b", by), measure.vars = olc, variable.name = "olcu", value.name = "x")[
    , .(alt = quantile(x, 0.025, names = FALSE, type = 7), ust = quantile(x, 0.975, names = FALSE, type = 7), b_medyan = median(x), b_sd = sd(x), B = sum(!is.na(x))), by = c(by, "olcu")]
  merge(uz_n, uz_b, by = c(by, "olcu"), sort = FALSE)
}

rb_perf <- function() {
  t0 <- Sys.time()
  if (!file.exists(rb_kilit_dosya)) stop("RB eşleme kilidi yok; önce LIFE1_RB_ADIM=esle")
  kilit <- jsonlite::fromJSON(rb_kilit_dosya)
  if (sha256_dosya(rb_esleme_dosya) != kilit$esleme_sha256 || sha256_dosya(rb_cerceve_dosya) != kilit$cerceve_sha256) stop("RB eşlemesi kilitten sonra değişti")
  rapor <- readLines(file.path(rev1_kok, "Rapor.md"), encoding = "UTF-8", warn = FALSE)
  if (!any(grepl(substr(kilit$esleme_sha256, 1, 16), rapor, fixed = TRUE))) stop("RB eşleme kilidi Rapor.md'ye yazılmadan performans hesaplanmaz")
  dk <- fread(file.path(rev1_dizin$sonuc, "rb_donuk_modeller.csv"))
  for (m in rb_modeller) if (sha256_dosya(file.path(rev1_kok, dk[model == m, dosya])) != dk[model == m, sha256]) stop("Dondurulmuş model SHA-256 tutmadı: ", m)
  rev1_log("RB performans başladı: dondurulmuş dört modelin SHA-256 özetleri rb_donuk_modeller.csv ile tuttu; eşleme kilidi ", kilit$zaman, " (", substr(kilit$esleme_sha256, 1, 16), ")")
  cer <- readRDS(rb_cerceve_dosya)
  v <- cer$v
  y <- v$phq_pos
  w <- v$w
  skor <- lapply(rb_modeller, function(m) {
    fit <- readRDS(file.path(rev1_kok, dk[model == m, dosya]))
    bv <- setdiff(grep("^b_", brms::variables(fit), value = TRUE), "b_Intercept")
    if (!setequal(bv, paste0("b_", sag[[m]]))) stop("Dondurulmuş model yordayıcıları sag ile uyuşmuyor: ", m)
    rb_tahmin(fit, sag[[m]], v)
  })
  names(skor) <- rb_modeller
  stopifnot(!anyNA(unlist(skor)))
  nokta <- rb_olc(matrix(w, ncol = 1L), 0L, skor, y, kap_izgara, rb_modeller)
  sec_fark <- nokta$egri[, max(abs(secilen / nokta$toplam$toplam - c))]
  if (sec_fark > 1e-9) stop("RB: seçilen ağırlıklı pay kapasiteye eşit değil")
  hhs <- sort(unique(v$hh))
  hh_i <- match(v$hh, hhs)
  carpan <- file.path(rb_dizin, sprintf("boot_carpan_B%d_t%d.rds", rb_B, rb_boot_tohum))
  if (!file.exists(carpan)) {
    set.seed(rb_boot_tohum)
    Mh <- matrix(0L, length(hhs), rb_B)
    for (b in seq_len(rb_B)) Mh[, b] <- tabulate(sample.int(length(hhs), length(hhs), replace = TRUE), length(hhs))
    saveRDS(Mh, carpan)
  }
  Mh <- readRDS(carpan)
  stopifnot(all(colSums(Mh) == length(hhs)))
  boot_dosya <- file.path(rb_dizin, sprintf("boot_sonuc_B%d_t%d.rds", rb_B, rb_boot_tohum))
  if (!file.exists(boot_dosya)) {
    parcalar <- split(seq_len(rb_B), ceiling(seq_len(rb_B) / 50L))
    plan(multisession, workers = rb_isci)
    on.exit(plan(sequential), add = TRUE)
    bs <- future_map(parcalar, function(cols) {
      invisible(list(rb_olc, secim_kesri, auc_agirlikli, kal_f, kap_izgara, rb_modeller, skor, y, w, Mh, hh_i))
      rb_olc(w * Mh[hh_i, cols, drop = FALSE], cols, skor, y, kap_izgara, rb_modeller)
    }, .options = furrr_options(seed = NULL, scheduling = Inf, packages = c("data.table", "stats")))
    plan(sequential)
    boot <- lapply(c("egri", "auc", "kal", "toplam"), function(k) rbindlist(lapply(bs, `[[`, k)))
    names(boot) <- c("egri", "auc", "kal", "toplam")
    saveRDS(boot, boot_dosya)
    rm(bs)
  }
  boot <- readRDS(boot_dosya)
  eg_n <- rb_egri_tam(nokta, kap_izgara)
  eg_b <- rb_egri_tam(boot, kap_izgara)
  egri_oz <- rb_ozet(eg_n[, !"b"], eg_b, c("strateji", "c"), c("D", "Sens", "PPV"))
  fark <- function(eg) rbindlist(lapply(rb_karsitliklar, function(k) {
    x <- merge(eg[strateji == k[1], .(b, c, D1 = D, S1 = Sens)], eg[strateji == k[2], .(b, c, D0 = D, S0 = Sens)], by = c("b", "c"))
    x[, .(b, c, karsilastirma = paste(k[1], "−", k[2]), fark = D1 - D0, fark_sens = S1 - S0)]
  }))
  fark_oz <- rb_ozet(fark(eg_n)[, !"b"], fark(eg_b), c("karsilastirma", "c"), c("fark", "fark_sens"))
  auc_fark <- function(au) {
    g <- dcast(au, b ~ model, value.var = "AUC")
    rbindlist(lapply(rb_karsitliklar[1:3], function(k) data.table(b = g$b, karsilastirma = paste(k[1], "−", k[2]), fark = g[[k[1]]] - g[[k[2]]])))
  }
  auc_oz <- rb_ozet(nokta$auc[, !"b"], boot$auc, "model", "AUC")
  auc_fark_oz <- rb_ozet(auc_fark(nokta$auc)[, !"b"], auc_fark(boot$auc), "karsilastirma", "fark")
  kal_oz <- rb_ozet(nokta$kal[, !"b"], boot$kal, "model", c("egim", "kesisim", "oe"))
  sonuc <- list(kilit = kilit, n = nrow(v), hane = length(hhs), pozitif = sum(y), p = sum(w * y) / sum(w), B = rb_B, tohum = rb_boot_tohum, isci = rb_isci,
                secim = "full 2025 sample, weighted quantile of the predicted probability (no folds in 2025); fractional inclusion at ties",
                egri = egri_oz, fark = fark_oz, auc = auc_oz, auc_fark = auc_fark_oz, kal = kal_oz, sec_fark = sec_fark,
                dakika = as.numeric(difftime(Sys.time(), t0, units = "mins")))
  saveRDS(sonuc, rb_sonuc_dosya)
  fwrite(egri_oz, file.path(rb_dizin, "rb_D_kapasite.csv"))
  fwrite(fark_oz, file.path(rb_dizin, "rb_fark_kapasite.csv"))
  fwrite(rbind(auc_oz[, .(karsilastirma = model, olcu, tahmin, alt, ust, b_medyan, b_sd, B)], auc_fark_oz[, .(karsilastirma, olcu = "fark_AUC", tahmin, alt, ust, b_medyan, b_sd, B)]),
         file.path(rb_dizin, "rb_auc.csv"))
  fwrite(kal_oz, file.path(rb_dizin, "rb_kalibrasyon.csv"))
  f20 <- fark_oz[karsilastirma == "M1 − M0" & abs(c - 0.20) < 1e-9 & olcu == "fark"]
  rev1_log(sprintf("RB performans bitti: 2025, n = %d; M1 − M0 (0,20) = %.3f (%.3f, %.3f); B = %d hane bootstrap'ı (tohum %d, modeller sabit); %.1f dk",
                   nrow(v), f20$tahmin, f20$alt, f20$ust, rb_B, rb_boot_tohum, sonuc$dakika))
  invisible(sonuc)
}

rb_madde_karsilastir <- function() {
  kmap <- readRDS(file.path(rev1_kok, "R_Data ve Python Data", "kodlama_sozlugu_kmap_vlab.rds"))$kmap
  hazirla <- function(d) {
    d[, w := agirlik_cevir(FERTFAKTOR)]
    d[, yas := as.integer(YAS)]
    phq_puanla(d, kmap)
    uygunluk_isaretle(d)
    d[uygun == TRUE]
  }
  d22 <- hazirla(as.data.table(arrow::read_parquet(file.path(rev1_kok, "R_Data ve Python Data", "tsa2022.parquet"))))
  d25 <- hazirla(copy(rb_ham_oku()$d))
  tek <- function(u, yil) rbind(rbindlist(lapply(phq_maddeleri, function(v) {
    p <- u[[paste0("p_", v)]]
    data.table(yil = yil, madde = v, sifir_disi = 100 * sum(u$w * (p > 0)) / sum(u$w), ort = sum(u$w * p) / sum(u$w))
  })), data.table(yil = yil, madde = c("PHQ-8 toplam > 0", "PHQ-8 ≥ 10"), sifir_disi = c(100 * sum(u$w * (u$phq8 > 0)) / sum(u$w), 100 * sum(u$w * u$phq_pos) / sum(u$w)),
                  ort = c(sum(u$w * u$phq8) / sum(u$w), NA_real_)))
  out <- dcast(rbind(tek(d22, 2022L), tek(d25, 2025L)), madde ~ yil, value.var = c("sifir_disi", "ort"))
  out <- out[match(c(phq_maddeleri, "PHQ-8 toplam > 0", "PHQ-8 ≥ 10"), madde)]
  fwrite(out, file.path(rb_dizin, "phq_madde_2022_2025.csv"), bom = TRUE)
  rev1_log(sprintf("RB PHQ madde karşılaştırması (uygun grup, ağırlıklı; tanımlayıcı, eşleme değişmedi): PHQ-8 ortalaması 2022 %.2f, 2025 %.2f; PHQ-8 ≥ 10 %.2f%% ve %.2f%%",
                   out[madde == "PHQ-8 toplam > 0", ort_2022], out[madde == "PHQ-8 toplam > 0", ort_2025], out[madde == "PHQ-8 ≥ 10", sifir_disi_2022], out[madde == "PHQ-8 ≥ 10", sifir_disi_2025]))
  out
}
