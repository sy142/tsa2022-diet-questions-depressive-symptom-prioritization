ra_dizin <- file.path(rev1_dizin$veri, "ra")
dir.create(ra_dizin, showWarnings = FALSE, recursive = TRUE)
ra_tohum_taban <- 20261201L
ra_ayar <- list(warmup = 1000L, ornek = 1500L, adapt_delta = 0.9, kat_sayisi = 10L)
ra_modeller <- c("M0", "M1")
ra_isci <- as.integer(Sys.getenv("LIFE1_RA_ISCI", "3"))
ra_bmax <- 300L

ra_akislar <- function(n = ra_bmax) {
  eski <- RNGkind()
  on.exit(RNGkind(eski[1], eski[2], eski[3]), add = TRUE)
  RNGkind("L'Ecuyer-CMRG")
  set.seed(ra_tohum_taban)
  s <- .Random.seed
  out <- vector("list", n)
  for (b in seq_len(n)) {
    out[[b]] <- s
    s <- parallel::nextRNGStream(s)
  }
  out
}

ra_veri_kur <- function(akis) {
  assign(".Random.seed", akis, envir = globalenv())
  hhs <- sort(unique(a$hh))
  cekilen <- sample.int(length(hhs), length(hhs), replace = TRUE)
  satirlar <- split(seq_len(nrow(a)), match(a$hh, hhs))
  parca <- lapply(seq_along(cekilen), function(j) {
    i <- satirlar[[cekilen[j]]]
    data.table(sira = i, kopya = j)
  })
  idx <- rbindlist(parca)
  v <- a[idx$sira]
  v[, `:=`(kume = hh, id_ozgun = id, kopya = idx$kopya)]
  v[, id := paste(id_ozgun, kopya, sep = "_k")]
  kumeler <- sort(unique(v$kume))
  kat_h <- sample(rep_len(seq_len(ra_ayar$kat_sayisi), length(kumeler)))
  v[, kat := kat_h[match(kume, kumeler)]]
  tohumlar <- sample.int(.Machine$integer.max, 2L * ra_ayar$kat_sayisi * length(ra_modeller))
  list(v = v, tohumlar = tohumlar, n_hane_tekil = length(kumeler))
}

ra_uyum_ok <- function(tn) is.finite(tn$rhat_max) && tn$rhat_max <= 1.01 && tn$diverjans == 0

ra_kat_uydur <- function(v, k, m, tohum1, tohum2) {
  egt <- v[kat != k]
  tst <- v[kat == k]
  if (length(intersect(egt$kume, tst$kume))) stop("küme sızıntısı: kat ", k)
  sutun <- sag[[m]]
  denemeler <- list()
  fit <- NULL
  for (tohum in c(tohum1, tohum2)) {
    t1 <- Sys.time()
    f <- tryCatch(brm_kur(egt, sutun, sd_b_ana, iter = ra_ayar$warmup + ra_ayar$ornek, warmup = ra_ayar$warmup, tohum = tohum, adapt_delta = ra_ayar$adapt_delta),
                  error = function(e) e)
    if (inherits(f, "error")) {
      fit <- NULL
      denemeler[[length(denemeler) + 1L]] <- data.table(model = m, kat = k, tohum = tohum, dakika = as.numeric(difftime(Sys.time(), t1, units = "mins")),
                                                        rhat_max = NA_real_, diverjans = NA_real_, hata = conditionMessage(f))
      next
    }
    fit <- f
    if (nrow(fit$data) != nrow(egt)) stop("brms satır düşürdü")
    tn <- cbind(data.table(model = m, kat = k, tohum = tohum, dakika = as.numeric(difftime(Sys.time(), t1, units = "mins"))), tani_f(fit, sutun))
    denemeler[[length(denemeler) + 1L]] <- tn
    if (ra_uyum_ok(tn)) break
  }
  if (is.null(fit)) return(list(id = tst$id, p_hat = rep(NA_real_, nrow(tst)), ok = FALSE, tani = rbindlist(denemeler, fill = TRUE)))
  tn_son <- denemeler[[length(denemeler)]]
  dm <- as_draws_matrix(as_draws_array(fit, variable = c("b_Intercept", paste0("b_", sutun))))
  Xt <- as.matrix(tst[, ..sutun])
  p_hat <- colMeans(plogis(dm[, paste0("b_", sutun), drop = FALSE] %*% t(Xt) + as.numeric(dm[, "b_Intercept"])))
  list(id = tst$id, p_hat = p_hat, ok = ra_uyum_ok(tn_son), tani = rbindlist(denemeler, fill = TRUE))
}

ra_olcu <- function(v, skor) {
  yy <- v$phq_pos
  ww <- v$w
  W <- sum(ww)
  D <- lapply(ra_modeller, function(m) {
    fl <- tabakali_secim(skor[[m]], ww, kap_izgara, v$kat)
    vapply(fl, function(f) 1000 * sum(ww * f * yy) / W, 0)
  })
  names(D) <- ra_modeller
  auc <- vapply(ra_modeller, function(m) auc_agirlikli(skor[[m]], yy, ww), 0)
  list(D = D, auc = auc)
}

ra_tekrar <- function(b, akis, kontrol = FALSE) {
  dosya <- file.path(ra_dizin, if (kontrol) "kontrol_testi.rds" else sprintf("tekrar_%04d.rds", b))
  if (file.exists(dosya)) return(dosya)
  t0 <- Sys.time()
  options(cmdstanr_write_stan_file_dir = stan_dir)
  if (kontrol) {
    v <- copy(a)[, `:=`(kume = hh, kat = kat_r1)]
    tohumlar <- as.integer(unlist(lapply(seq_len(ra_ayar$kat_sayisi), function(k) c(cv_tohum("M0", "ana", 1L, k), cv_tohum("M1", "ana", 1L, k)))))
    tohumlar <- c(tohumlar, tohumlar + 7L)
    hane_tekil <- uniqueN(a$hh)
  } else {
    kur <- ra_veri_kur(akis)
    v <- kur$v
    tohumlar <- kur$tohumlar
    hane_tekil <- kur$n_hane_tekil
  }
  sonuc <- list()
  tani <- list()
  n_is <- ra_ayar$kat_sayisi * length(ra_modeller)
  sira <- 0L
  for (k in seq_len(ra_ayar$kat_sayisi)) for (m in ra_modeller) {
    sira <- sira + 1L
    r <- ra_kat_uydur(v, k, m, tohumlar[sira], tohumlar[n_is + sira])
    sonuc[[length(sonuc) + 1L]] <- data.table(model = m, id = r$id, p_hat = r$p_hat)
    tani[[length(tani) + 1L]] <- cbind(r$tani, son_ok = r$ok)
  }
  tahmin <- rbindlist(sonuc)
  tani <- rbindlist(tani, fill = TRUE)
  basarili <- all(tani[, .(ok = son_ok[.N]), by = .(model, kat)]$ok)
  skor <- lapply(ra_modeller, function(m) tahmin[model == m][match(v$id, id), p_hat])
  names(skor) <- ra_modeller
  stopifnot(!basarili || !anyNA(unlist(skor)))
  o <- if (!anyNA(unlist(skor))) ra_olcu(v, skor) else list(D = list(M0 = rep(NA_real_, length(kap_izgara)), M1 = rep(NA_real_, length(kap_izgara))), auc = c(M0 = NA_real_, M1 = NA_real_))
  unlink(list.files(tempdir(), pattern = "^model_[0-9a-f]+-.*\\.csv$", full.names = TRUE))
  satir <- data.table(b = b, durum = if (basarili) "basarili" else "basarisiz", n_satir = nrow(v), n_hane_tekil = hane_tekil,
                      dakika = as.numeric(difftime(Sys.time(), t0, units = "mins")),
                      rhat_max = suppressWarnings(max(tani$rhat_max, na.rm = TRUE)), diverjans_toplam = sum(tani$diverjans, na.rm = TRUE),
                      yeniden_uyum = sum(duplicated(tani[, .(model, kat)])),
                      auc_M0 = o$auc[["M0"]], auc_M1 = o$auc[["M1"]], dAUC = o$auc[["M1"]] - o$auc[["M0"]])
  for (j in seq_along(kap_izgara)) {
    cc <- sprintf("%02d", round(100 * kap_izgara[j]))
    set(satir, j = paste0("D_M0_c", cc), value = o$D$M0[j])
    set(satir, j = paste0("D_M1_c", cc), value = o$D$M1[j])
    set(satir, j = paste0("Delta_c", cc), value = o$D$M1[j] - o$D$M0[j])
  }
  saveRDS(list(satir = satir, tani = tani), dosya)
  dosya
}

ra_anahtar <- function() substr(rlang::hash(list(ra_ayar, ra_tohum_taban, lapply(list(ra_veri_kur, ra_kat_uydur, ra_olcu, ra_uyum_ok, ra_tekrar, brm_kur, prior_kur), deparse),
                                                 sd_b_ana, sag[ra_modeller], kap_izgara)), 1, 10)

ra_anahtar_denetle <- function() {
  af <- file.path(ra_dizin, "anahtar.txt")
  k <- ra_anahtar()
  if (file.exists(af) && !identical(readLines(af), k)) stop("RA kodu ya da ayarı tekrar dosyaları yazıldıktan sonra değişti (anahtar ", readLines(af), " → ", k, "); ra/ boşaltılmadan devam edilmez")
  writeLines(k, af)
  k
}

ra_kos <- function(b_listesi, isci = ra_isci, etiket = "") {
  stopifnot(max(b_listesi) <= ra_bmax)
  anahtar <- ra_anahtar_denetle()
  akislar <- ra_akislar()
  eksik <- b_listesi[!file.exists(file.path(ra_dizin, sprintf("tekrar_%04d.rds", b_listesi)))]
  rev1_log(sprintf("RA %s: planlanan %d tekrar, eksik %d, eşzamanlı %d tekrar × 4 zincir; kod anahtarı %s", etiket, length(b_listesi), length(eksik), isci, anahtar))
  if (!length(eksik)) return(invisible(TRUE))
  rev1_derle(ra_modeller)
  plan(multisession, workers = isci)
  on.exit(plan(sequential), add = TRUE)
  invisible(future_map(eksik, function(b) {
    invisible(list(ra_tekrar, ra_veri_kur, ra_kat_uydur, ra_olcu, ra_uyum_ok, brm_kur, prior_kur, tani_f, ebfmi_f, tabakali_secim, secim_kesri, auc_agirlikli,
                   a, sag, sd_b_ana, kap_izgara, stan_dir, ra_dizin, ra_ayar, ra_modeller, cv_tohum))
    ra_tekrar(b, akislar[[b]])
  }, .options = furrr_options(seed = NULL, scheduling = Inf, packages = c("data.table", "brms", "posterior"))))
  plan(sequential)
  sureler <- rbindlist(lapply(b_listesi, function(b) readRDS(file.path(ra_dizin, sprintf("tekrar_%04d.rds", b)))$satir[, .(b, dakika)]))
  rev1_log(sprintf("RA %s bitti: tekrar başına ortalama %.1f dk duvar süresi (%d tekrar eşzamanlı); verim ≈ %.1f tekrar/saat", etiket, mean(sureler$dakika), isci,
                   60 * isci / mean(sureler$dakika)))
  invisible(sureler)
}

ra_kontrol_testi <- function() {
  rev1_derle(ra_modeller)
  t0 <- Sys.time()
  dosya <- ra_tekrar(0L, NULL, kontrol = TRUE)
  k <- readRDS(dosya)$satir
  rev1_log(sprintf("RA kontrol testi (özgün veri, 1. kat ataması, %d + %d): Δ(0.20) = %.3f (gönderilmiş 0.608); ΔAUC = %.4f; %.1f dk",
                   ra_ayar$warmup, ra_ayar$ornek, k$Delta_c20, k$dAUC, as.numeric(difftime(Sys.time(), t0, units = "mins"))))
  k
}

ra_ozet <- function() {
  dosyalar <- sort(list.files(ra_dizin, pattern = "^tekrar_[0-9]{4}\\.rds$", full.names = TRUE))
  tk <- rbindlist(lapply(dosyalar, function(f) readRDS(f)$satir), fill = TRUE)
  tani <- rbindlist(lapply(dosyalar, function(f) cbind(b = readRDS(f)$satir$b, readRDS(f)$tani)), fill = TRUE)
  list(tekrarlar = tk, tani = tani)
}

ra_ozetle <- function() {
  kilit <- jsonlite::fromJSON(file.path(ra_dizin, "B_kilidi.json"))
  B <- as.integer(kilit$B)
  tk <- ra_ozet()$tekrarlar[b <= B]
  setorder(tk, b)
  ok <- tk[durum == "basarili"]
  sutun <- c(c10 = "Delta_c10", c20 = "Delta_c20", c30 = "Delta_c30", dAUC = "dAUC")
  f_n <- function(cc) fark_oz[karsilastirma == "M1 − M0" & abs(c - cc) < 1e-9 & olcu == "fark", tahmin]
  f_b <- function(cc) fark_b[karsilastirma == "M1 − M0" & abs(c - cc) < 1e-9, fark]
  nokta <- c(c10 = f_n(0.10), c20 = f_n(0.20), c30 = f_n(0.30), dAUC = performans[model == "M1 − M0" & olcu == "AUC", tahmin])
  kos <- list(c10 = f_b(0.10), c20 = f_b(0.20), c30 = f_b(0.30), dAUC = auc_b[model == "M1 − M0", AUC])
  satir <- function(tur, x, k) {
    ga <- yuzdelik_ga(x)
    mc <- uc_mc_hatasi(x, 10L)
    sd_g <- vapply(split(x, rep_len(seq_len(10L), length(x))), sd, 0)
    data.table(tur = tur, olcu = k, tahmin = nokta[[k]], alt = ga[["alt"]], ust = ga[["ust"]], b_medyan = median(x), b_sd = sd(x), B = length(x), mc_alt = mc[["alt_mcse"]], mc_ust = mc[["ust_mcse"]],
               mc_sd = sd(sd_g) / sqrt(10))
  }
  tab <- rbind(rbindlist(lapply(names(sutun), function(k) satir("kosullu", kos[[k]], k))),
               rbindlist(lapply(names(sutun), function(k) satir("yeniden", ok[[sutun[[k]]]], k))))
  list(B = B, kilit = kilit, tamamlanan = nrow(tk), basarili = nrow(ok), basarisiz = tk[, sum(durum == "basarisiz")], eksik = B - nrow(tk),
       yeniden_uyum = sum(tk$yeniden_uyum), diverjans = sum(tk$diverjans_toplam), rhat_max = max(tk$rhat_max), dakika_ort = mean(tk$dakika), tablo = tab, tekrarlar = tk)
}
