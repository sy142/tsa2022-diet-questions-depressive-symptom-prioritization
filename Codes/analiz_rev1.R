options(warn = 1, width = 160, datatable.print.nrows = 200, scipen = 6)
suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
})
source("Codes/rev1_ortak.R")
rev1_asamalar <- strsplit(Sys.getenv("LIFE1_REV1_ASAMA", if (Sys.getenv("LIFE1_RA") == "1" || Sys.getenv("LIFE1_RB") == "1" || Sys.getenv("LIFE1_AE") == "1") "kapi" else "kapi,rc,mas,rd,re,cikti"), ",", fixed = TRUE)[[1]]
rev1_log("analiz_rev1.R başladı; aşamalar: ", paste(rev1_asamalar, collapse = ", "), "; R ", R.version.string, "; platform ", R.version$platform)

source("Codes/rev1_kapi.R")
kapi_kos_onbellekli()
rev1_ozet_dosya <- file.path(rev1_dizin$sonuc, "rev1_ozet.rds")
rev1 <- if (file.exists(rev1_ozet_dosya)) readRDS(rev1_ozet_dosya) else list()
rev1$kapi$onbellekli <- kapi_karsilastir(kapi_kok, "onbellekli")
rev1$kapi$kat_hane <- kat_hane_kontrolu(a)
saveRDS(rev1, rev1_ozet_dosya)

source("Codes/rev1_modeller.R")
source("Codes/rev1_rc_rd.R")
source("Codes/rev1_re.R")
source("Codes/rev1_cikti.R")

if (Sys.getenv("LIFE1_RA") == "1") {
  source("Codes/rev1_ra.R")
  ra_adim <- strsplit(Sys.getenv("LIFE1_RA_ADIM", "kontrol"), ",", fixed = TRUE)[[1]]
  if ("kontrol" %in% ra_adim) {
    rev1$ra$kontrol <- ra_kontrol_testi()
    saveRDS(rev1, rev1_ozet_dosya)
    if (rev1$ra$kontrol$durum != "basarili" || abs(rev1$ra$kontrol$Delta_c20 - 0.61) > 0.3) stop("RA kontrol testi geçmedi; pilot ve uzun koşu başlatılmadı")
  }
  if (any(c("pilot", "kos") %in% ra_adim) && !isTRUE(abs(readRDS(file.path(ra_dizin, "kontrol_testi.rds"))$satir$Delta_c20 - 0.61) <= 0.3)) stop("RA kontrol testi yok ya da geçmedi")
  if ("pilot" %in% ra_adim) ra_kos(1:3, etiket = "pilot")
  if ("kos" %in% ra_adim) ra_kos(seq_len(as.integer(Sys.getenv("LIFE1_RA_B"))), etiket = "ana koşu")
}
if (Sys.getenv("LIFE1_RB") == "1") {
  source("Codes/rev1_rb.R", encoding = "UTF-8")
  rb_adim <- strsplit(Sys.getenv("LIFE1_RB_ADIM", "esle"), ",", fixed = TRUE)[[1]]
  if ("esle" %in% rb_adim) rb_esle()
  if ("madde" %in% rb_adim) rb_madde_karsilastir()
  if ("perf" %in% rb_adim) rb_perf()
}
if (Sys.getenv("LIFE1_AE") == "1") {
  source("Codes/rev1_ae.R", encoding = "UTF-8")
  ae_adim <- strsplit(Sys.getenv("LIFE1_AE_ADIM", "kat,icfold,dep"), ",", fixed = TRUE)[[1]]
  if ("kat" %in% ae_adim) saveRDS(ae_kat_bilesimi(), file.path(ae_dizin, "ae2_sonuc.rds"))
  if ("icfold" %in% ae_adim) ae_icfold()
  if ("dep" %in% ae_adim) ae_depresyon()
}
if ("rb_dondur" %in% rev1_asamalar) {
  rev1$rb$donuk <- rb_dondur()
  saveRDS(rev1, rev1_ozet_dosya)
}
if ("rc" %in% rev1_asamalar) {
  rev1$rc <- rc_kos()
  rev1$sinir <- sinir_gecisi()
  saveRDS(rev1, rev1_ozet_dosya)
}
if ("mas" %in% rev1_asamalar) {
  rev1$ml <- NULL
  rev1$mas <- mas_kos()
  saveRDS(rev1, rev1_ozet_dosya)
}
if ("rd" %in% rev1_asamalar) {
  rev1$rd <- rd_kos()
  saveRDS(rev1, rev1_ozet_dosya)
}
if ("re" %in% rev1_asamalar) {
  rev1$re <- re_kos()
  saveRDS(rev1, rev1_ozet_dosya)
}
if ("cikti" %in% rev1_asamalar) {
  rb_sonuc_yol <- file.path(rev1_dizin$veri, "rb", "rb_sonuc.rds")
  if (file.exists(rb_sonuc_yol)) rev1$rb_yeni <- readRDS(rb_sonuc_yol)
  ra_kilit_yol <- file.path(rev1_dizin$veri, "ra", "B_kilidi.json")
  if (file.exists(ra_kilit_yol)) {
    ra_B <- as.integer(jsonlite::fromJSON(ra_kilit_yol)$B)
    ra_var <- sum(file.exists(file.path(rev1_dizin$veri, "ra", sprintf("tekrar_%04d.rds", seq_len(ra_B)))))
    if (ra_var == ra_B) {
      source("Codes/rev1_ra.R", encoding = "UTF-8")
      rev1$ra_yeni <- ra_ozetle()
    } else {
      rev1_log("RA: ", ra_B - ra_var, " tekrar eksik; Table R1-T6 ve sayilar.json RA bloğu bu koşuda üretilmedi")
    }
  }
  rev1_ciktilar(rev1)
}
rev1_log("analiz_rev1.R bitti")
