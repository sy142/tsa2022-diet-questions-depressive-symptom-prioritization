rev1_kok <- normalizePath(getwd(), winslash = "/")
if (!file.exists(file.path(rev1_kok, "Codes", "analiz_rev1.R"))) stop("analiz_rev1.R proje kökünden çalıştırılmalı: ", rev1_kok)
rev1_dizin <- list(sonuc = "Results/Rev1", log = "Results/Rev1/log", kapi = "Results/Rev1/kapi", denetim = "Results/Rev1/denetim", figur = "Figures/Rev1",
                   veri = "R_Data ve Python Data/rev1", figur_veri = "R_Data ve Python Data/rev1/figur_verileri", hakem = "Hakem")
rev1_dizin <- lapply(rev1_dizin, function(k) file.path(rev1_kok, k))
for (k in rev1_dizin) dir.create(k, showWarnings = FALSE, recursive = TRUE)
rev1_log_dosya <- file.path(rev1_dizin$log, "analiz_rev1_log.txt")
Sys.setenv(PYTHONIOENCODING = "utf-8")

rev1_log <- function(...) {
  satir <- paste0(format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), " | ", paste0(...))
  cat(satir, "\n")
  cat(satir, "\n", file = rev1_log_dosya, append = TRUE)
  invisible(satir)
}

rev1_python <- function() {
  p <- Sys.getenv("PY_YORUMLAYICI", "")
  if (nzchar(p)) return(p)
  aday <- c(path.expand("~/veri-ortami/bin/python3"), file.path(Sys.getenv("USERPROFILE"), "veri-ortami", "Scripts", "python.exe"), Sys.which("python"), Sys.which("python3"))
  aday <- aday[nzchar(aday) & file.exists(aday) & !grepl("WindowsApps", aday, fixed = TRUE)]
  if (!length(aday)) stop("Python yorumlayıcısı bulunamadı; PY_YORUMLAYICI ortam değişkeniyle verilmeli")
  normalizePath(aday[1], winslash = "/")
}

dizin_bagla <- function(bag, hedef) {
  hedef <- normalizePath(hedef, winslash = "/", mustWork = TRUE)
  if (file.exists(bag)) return(invisible(bag))
  dir.create(dirname(bag), showWarnings = FALSE, recursive = TRUE)
  ok <- if (.Platform$OS.type == "windows") Sys.junction(hedef, bag) else file.symlink(hedef, bag)
  if (!isTRUE(ok)) stop("Dizin bağlantısı kurulamadı: ", bag, " -> ", hedef)
  invisible(bag)
}

sha256_dosya <- function(yol) unname(tools::sha256sum(yol))

bicim_eksi <- "−"
bicim_tire <- "–"
bicim_sayi <- function(x, d = 0, eksi_sifir = TRUE) {
  out <- rep("", length(x))
  ok <- !is.na(x)
  r <- round(x[ok], d)
  r[r == 0] <- 0
  buyuk <- abs(r) >= 10000
  s <- formatC(abs(r), format = "f", digits = d, big.mark = "")
  s[buyuk] <- formatC(abs(r[buyuk]), format = "f", digits = d, big.mark = ",")
  out[ok] <- paste0(ifelse(r < 0, bicim_eksi, ""), s)
  sifir_eksi <- ok & x < 0 & round(x, d) == 0 & eksi_sifir
  out[sifir_eksi] <- paste0(bicim_eksi, formatC(0, format = "f", digits = d))
  out
}
bicim_n <- function(n) bicim_sayi(n, 0)
bicim_ga <- function(e, l, u, d = 2) paste0(bicim_sayi(e, d, eksi_sifir = FALSE), " (", bicim_sayi(l, d), ", ", bicim_sayi(u, d), ")")
bicim_aralik <- function(l, u, d = 2) ifelse(!is.na(l) & (l < 0 | u < 0), paste(bicim_sayi(l, d), "to", bicim_sayi(u, d)), paste0(bicim_sayi(l, d), bicim_tire, bicim_sayi(u, d)))
bicim_yuzde <- function(x, d = 1) bicim_sayi(100 * x, d)

yuzdelik_ga <- function(x) c(alt = unname(quantile(x, 0.025, type = 7)), ust = unname(quantile(x, 0.975, type = 7)))
uc_mc_hatasi <- function(x, grup_sayisi = 10L) {
  g <- rep_len(seq_len(grup_sayisi), length(x))
  uclar <- t(vapply(split(x, g), yuzdelik_ga, c(alt = 0, ust = 0)))
  c(alt_mcse = sd(uclar[, "alt"]) / sqrt(grup_sayisi), ust_mcse = sd(uclar[, "ust"]) / sqrt(grup_sayisi))
}

json_duzlestir <- function(nesne, yol = "") {
  if (is.list(nesne) && length(nesne)) {
    ad <- names(nesne)
    if (is.null(ad)) ad <- as.character(seq_along(nesne))
    unlist(lapply(seq_along(nesne), function(k) json_duzlestir(nesne[[k]], paste0(yol, "/", ad[k]))), recursive = FALSE)
  } else {
    setNames(list(nesne), yol)
  }
}
