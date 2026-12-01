kapi_kok <- file.path(rev1_dizin$veri, "taban")
kapi_taban_json <- "Teslim/tsa2022-diet-questions-depressive-symptom-prioritization_v1.0.0/Results/sayilar.json"
kapi_zaman_anahtari <- "sure|dakika|olusturma|model_sureleri|adim_sureleri"
gonderilmis_model_anahtari <- "dce0d320"

kapi_hazirla <- function(kok_hedef, onbellek = TRUE) {
  dir.create(file.path(kok_hedef, "R_Data ve Python Data"), recursive = TRUE, showWarnings = FALSE)
  dir.create(file.path(kok_hedef, "Results", "log"), recursive = TRUE, showWarnings = FALSE)
  dizin_bagla(file.path(kok_hedef, "Codes"), "Codes")
  if (onbellek) dizin_bagla(file.path(kok_hedef, "R_Data ve Python Data", "onbellek"), "R_Data ve Python Data/onbellek")
  pilot_hedef <- file.path(kok_hedef, "Results", "log", "pilot_sureleri.csv")
  if (!file.exists(pilot_hedef)) file.copy("Results/log/pilot_sureleri.csv", pilot_hedef)
  invisible(kok_hedef)
}

kapi_ortam <- function(sadece_onbellek) {
  Sys.setenv(TSA_KAYNAK = normalizePath("R_Data ve Python Data/kaynak", winslash = "/"), PY_YORUMLAYICI = rev1_python(), LIFE1_ISCI_BOOT = Sys.getenv("LIFE1_REV1_ISCI_BOOT", "6"))
  if (sadece_onbellek) {
    stopifnot(file.exists(file.path("R_Data ve Python Data/onbellek", sprintf("tam_M0_w1000_s1500_t20261111_%s.rds", gonderilmis_model_anahtari))))
    Sys.setenv(LIFE1_SADECE_ONBELLEK = "1", LIFE1_MODEL_ANAHTARI = gonderilmis_model_anahtari)
  } else {
    Sys.unsetenv(c("LIFE1_SADECE_ONBELLEK", "LIFE1_MODEL_ANAHTARI"))
  }
}

kapi_kos_onbellekli <- function() {
  kapi_hazirla(kapi_kok, onbellek = TRUE)
  kapi_ortam(TRUE)
  eski <- setwd(kapi_kok)
  on.exit({
    setwd(eski)
    Sys.unsetenv(c("LIFE1_SADECE_ONBELLEK", "LIFE1_MODEL_ANAHTARI"))
  }, add = TRUE)
  rev1_log("Kapı (önbellekli): gönderilmiş analiz.R ayrı kökte, ham CSV'den başlıyor: ", kapi_kok)
  source("Codes/analiz.R", local = globalenv(), encoding = "UTF-8")
  rev1_log("Kapı (önbellekli): analiz.R bitti")
  invisible(TRUE)
}

kapi_karsilastir <- function(kok_hedef, etiket) {
  eski_liste <- jsonlite::fromJSON("Results/sayilar.json", simplifyVector = FALSE)
  eski_liste$rev1 <- NULL
  eski_yol <- file.path(rev1_dizin$kapi, "gonderilmis_sayilar_kok.json")
  jsonlite::write_json(eski_liste, eski_yol, auto_unbox = TRUE, digits = NA, pretty = TRUE)
  if (file.exists(kapi_taban_json)) {
    teslim <- jsonlite::fromJSON(kapi_taban_json, simplifyVector = FALSE)
    stopifnot(identical(json_duzlestir(teslim), json_duzlestir(eski_liste)))
  }
  yeni_yol <- file.path(kok_hedef, "Results", "sayilar.json")
  py_cikti <- system2(rev1_python(), c("-I", "-X", "utf8", shQuote(normalizePath("Codes/sayilar_karsilastir.py")), shQuote(normalizePath(eski_yol)), shQuote(normalizePath(yeni_yol))), stdout = TRUE)
  writeLines(py_cikti, file.path(rev1_dizin$kapi, sprintf("sayilar_karsilastirma_%s.txt", etiket)))
  eski <- json_duzlestir(eski_liste)
  yeni <- json_duzlestir(jsonlite::fromJSON(yeni_yol, simplifyVector = FALSE))
  anahtar <- union(names(eski), names(yeni))
  deger <- function(l, k) if (k %in% names(l) && length(l[[k]])) l[[k]] else NA
  tab <- rbindlist(lapply(anahtar, function(k) {
    e <- deger(eski, k)
    y <- deger(yeni, k)
    sayisal <- is.numeric(e) && is.numeric(y)
    data.table(anahtar = k, eski = as.character(e), yeni = as.character(y), yalniz_eskide = !k %in% names(yeni), yalniz_yenide = !k %in% names(eski),
               ayni = identical(e, y) || (sayisal && isTRUE(all.equal(e, y, tolerance = 0))), mutlak_fark = if (sayisal) abs(y - e) else NA_real_,
               zaman_alani = grepl(kapi_zaman_anahtari, k))
  }))
  fwrite(tab, file.path(rev1_dizin$kapi, sprintf("sayilar_anahtar_karsilastirma_%s.csv", etiket)))
  csv_eski <- list.files("Results", pattern = "\\.csv$", recursive = TRUE)
  csv_eski <- csv_eski[!grepl("^(log|Rev1)/", csv_eski)]
  csv_tab <- rbindlist(lapply(csv_eski, function(f) {
    yf <- file.path(kok_hedef, "Results", f)
    if (!file.exists(yf)) return(data.table(dosya = f, yeni_var = FALSE, md5_ayni = FALSE, boyut_ayni = NA, metin_sutun_ayni = NA, en_buyuk_sayisal_fark = NA_real_, en_buyuk_goreli_fark = NA_real_,
                                            goreli_sifirdan_uzak = NA_real_, mutlak_sifira_yakin = NA_real_))
    x <- fread(file.path("Results", f), colClasses = "character", fill = TRUE)
    z <- fread(yf, colClasses = "character", fill = TRUE)
    boyut <- identical(dim(x), dim(z)) && identical(names(x), names(z))
    metin_ayni <- NA
    fark <- NA_real_
    goreli <- NA_real_
    goreli_uzak <- NA_real_
    mutlak_yakin <- NA_real_
    if (boyut) {
      sayisal <- vapply(names(x), function(k) all(is.na(suppressWarnings(as.numeric(x[[k]]))) == (is.na(x[[k]]) | x[[k]] == "")), NA)
      metin_ayni <- all(vapply(names(x)[!sayisal], function(k) identical(x[[k]], z[[k]]), NA))
      xe <- as.numeric(unlist(lapply(names(x)[sayisal], function(k) as.numeric(x[[k]]))))
      xy <- as.numeric(unlist(lapply(names(x)[sayisal], function(k) as.numeric(z[[k]]))))
      fk <- abs(xe - xy)
      gk <- fk / pmax(1e-300, abs(xe))
      uzak <- !is.na(xe) & abs(xe) > 1e-6
      enb <- function(v) if (length(v) && any(!is.na(v))) max(c(0, v[is.finite(v)]), na.rm = TRUE) else 0
      fark <- enb(fk)
      goreli <- enb(gk)
      goreli_uzak <- enb(gk[uzak])
      mutlak_yakin <- enb(fk[!uzak])
    }
    data.table(dosya = f, yeni_var = TRUE, md5_ayni = unname(tools::md5sum(file.path("Results", f))) == unname(tools::md5sum(yf)), boyut_ayni = boyut,
               metin_sutun_ayni = metin_ayni, en_buyuk_sayisal_fark = fark, en_buyuk_goreli_fark = goreli, goreli_sifirdan_uzak = goreli_uzak, mutlak_sifira_yakin = mutlak_yakin)
  }))
  fwrite(csv_tab, file.path(rev1_dizin$kapi, sprintf("csv_karsilastirma_%s.csv", etiket)))
  yeni_json <- jsonlite::fromJSON(yeni_yol, simplifyVector = TRUE)
  d020 <- yeni_json$kapasite$delta_020
  dauc <- yeni_json$performans[["M1 − M0.AUC"]]
  bilinen <- data.table(
    buyukluk = c("Δ(0.20) nokta", "Δ(0.20) alt", "Δ(0.20) üst", "ΔAUC (M1 − M0)"),
    beklenen = c("0.61", "−0.89", "2.23", "0.020"),
    bulunan = c(bicim_sayi(d020$tahmin, 2), bicim_sayi(d020$alt, 2), bicim_sayi(d020$ust, 2), bicim_sayi(dauc$tahmin, 3)))
  bilinen[, tuttu := beklenen == bulunan]
  fwrite(bilinen, file.path(rev1_dizin$kapi, sprintf("bilinen_sayilar_%s.csv", etiket)))
  ozet <- list(etiket = etiket, anahtar_toplam = nrow(tab), zaman_disi_anahtar = tab[zaman_alani == FALSE, .N],
               zaman_disi_ayni = tab[zaman_alani == FALSE & ayni == TRUE, .N], zaman_disi_farkli = tab[zaman_alani == FALSE & ayni == FALSE, .N],
               en_buyuk_mutlak_fark = suppressWarnings(max(tab[zaman_alani == FALSE, mutlak_fark], na.rm = TRUE)),
               yalniz_eskide = tab[yalniz_eskide == TRUE, .N], yalniz_yenide = tab[yalniz_yenide == TRUE, .N],
               csv_toplam = nrow(csv_tab), csv_md5_ayni = csv_tab[md5_ayni == TRUE, .N], csv_metin_ayni = csv_tab[metin_sutun_ayni == TRUE, .N],
               csv_goreli_fark_1e9_alti = csv_tab[en_buyuk_goreli_fark < 1e-9, .N], csv_goreli_sifirdan_uzak = max(csv_tab$goreli_sifirdan_uzak, na.rm = TRUE),
               csv_mutlak = max(csv_tab$en_buyuk_sayisal_fark, na.rm = TRUE), csv_sifira_yakin_mutlak = max(csv_tab$mutlak_sifira_yakin, na.rm = TRUE), bilinen_tutan = bilinen[tuttu == TRUE, .N], bilinen_toplam = nrow(bilinen),
               python_ozet = py_cikti[1])
  rev1_log(sprintf("Kapı karşılaştırması (%s; taban Teslim v1.0.0): zaman dışı %d anahtarın %d'i aynı, %d farklı (en büyük fark %s); yalnız eskide %d, yalnız yenide %d; bilinen sayı %d/%d; csv md5 aynı %d/%d, metin sütunları aynı %d; sıfırdan uzak en büyük göreli fark %s, en büyük mutlak fark %s, sıfıra yakın en büyük mutlak fark %s",
                   etiket, ozet$zaman_disi_anahtar, ozet$zaman_disi_ayni, ozet$zaman_disi_farkli, format(ozet$en_buyuk_mutlak_fark), ozet$yalniz_eskide, ozet$yalniz_yenide, ozet$bilinen_tutan, ozet$bilinen_toplam,
                   ozet$csv_md5_ayni, ozet$csv_toplam, ozet$csv_metin_ayni, format(ozet$csv_goreli_sifirdan_uzak), format(ozet$csv_mutlak), format(ozet$csv_sifira_yakin_mutlak)))
  ozet
}

kat_hane_kontrolu <- function(veri) {
  tab <- rbindlist(lapply(1:5, function(r) veri[, .(kat_sayisi = uniqueN(get(paste0("kat_r", r)))), by = hh][, .(tekrar = r, hane = .N, birden_cok_katta = sum(kat_sayisi > 1))]))
  fwrite(tab, file.path(rev1_dizin$kapi, "kat_hane_gruplamasi.csv"))
  tab
}
