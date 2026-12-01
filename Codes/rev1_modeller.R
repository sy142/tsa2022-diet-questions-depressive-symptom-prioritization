suppressPackageStartupMessages({
  library(future)
  library(furrr)
})
rev1_isci <- as.integer(Sys.getenv("LIFE1_REV1_ISCI", "3"))
rev1_onbellek <- file.path(rev1_dizin$veri, "onbellek")
dir.create(rev1_onbellek, showWarnings = FALSE, recursive = TRUE)
sag$M1F <- c(sag$M0, blok$mey)
sag$M1V <- c(sag$M0, blok$seb)
sag$MAS <- c(sag$M0, blok$gun, blok$fa, blok$yak, blok$ilg, blok$kom)
rev1_model_sirasi <- c("M1F", "M1V", "MAS")
rev1_tohum_cv <- function(model, tekrar, kat) 20261200L + 1000L * tekrar + 10L * kat + (match(model, rev1_model_sirasi) + 11L) * 100000L

rev1_derle <- function(modeller = "M0") {
  derlenen <- getOption("rev1_derlenen", character(0))
  for (m in setdiff(modeller, derlenen)) {
    t1 <- Sys.time()
    invisible(brm_kur(a[seq_len(400)], sag[[m]], sd_b_ana, iter = 40L, warmup = 20L, tohum = 1L))
    derlenen <- c(derlenen, m)
    options(rev1_derlenen = derlenen)
    rev1_log(sprintf("Stan modeli (%s önceli) bu makinede derlendi ya da önbellekten alındı (%.1f dk)", m, as.numeric(difftime(Sys.time(), t1, units = "mins"))))
  }
  invisible(TRUE)
}

rev1_is_tanim <- function(model, tekrar = 1L, tohum = rev1_tohum_cv(model, tekrar, 1:10), sag_ad = model) {
  data.table(model = model, varyant = "ana", tekrar = tekrar, kat = 1:10, sag = sag_ad, agirlikli = FALSE, cek_sakla = FALSE, warmup = 1000L, ornek = 6000L, tohum = tohum)
}

cv_ortami <- function(veri, anahtar, dizin) {
  dir.create(dizin, showWarnings = FALSE, recursive = TRUE)
  e <- new.env(parent = globalenv())
  e$a <- veri
  e$model_anahtar <- anahtar
  e$cv_dir <- dizin
  e$cv_dosya <- cv_dosya
  environment(e$cv_dosya) <- e
  e$cv_is <- cv_is
  environment(e$cv_is) <- e
  e
}

cv_isleri_kos <- function(isler, ortam = globalenv(), isci = rev1_isci, etiket = "") {
  isler <- copy(isler)[, sira := .I]
  dosya_f <- get("cv_dosya", envir = ortam)
  is_f <- get("cv_is", envir = ortam)
  eksik <- isler[!file.exists(dosya_f(isler))]
  rev1_log(sprintf("CV işleri %s: planlanan %d, eksik %d, eşzamanlı %d", etiket, nrow(isler), nrow(eksik), isci))
  if (nrow(eksik)) {
    rev1_derle(unique(eksik$sag))
    plan(multisession, workers = isci)
    on.exit(plan(sequential), add = TRUE)
    invisible(future_map(split(eksik, by = "sira"), function(j) {
      invisible(list(cv_is, cv_dosya, brm_kur, prior_kur, tani_f, ebfmi_f, yakinsama_ok, sag, sd_b_ana, sd_b_genis, stan_dir))
      is_f(as.list(j))
    }, .options = furrr_options(seed = NULL, scheduling = Inf, packages = c("data.table", "brms", "posterior"))))
    plan(sequential)
    rev1_log(sprintf("CV işleri %s bitti", etiket))
  }
  okunan <- lapply(seq_len(nrow(isler)), function(i) {
    j <- isler[i]
    r <- readRDS(dosya_f(j))
    list(tahmin = data.table(id = r$id, model = j$model, tekrar = j$tekrar, kat = j$kat, p_hat = r$p_hat, mcse = r$mcse), tani = copy(r$tani)[, model := j$model])
  })
  list(tahmin = rbindlist(lapply(okunan, `[[`, "tahmin")), tani = rbindlist(lapply(okunan, `[[`, "tani")))
}

skor_sutunu <- function(tahmin, m, kimlik = a$id) {
  x <- tahmin[model == m]
  stopifnot(nrow(x) == length(kimlik), !anyDuplicated(x$id))
  x[match(kimlik, id), p_hat]
}

kapasite_boot <- function(skorlar, tabakalar, yy, kapasiteler, anahtar_ek, isci = rev1_isci, parca = 100L) {
  dosya <- file.path(rev1_onbellek, sprintf("kapasite_boot_%s.rds", substr(rlang::hash(list(skorlar, tabakalar, yy, kapasiteler, w, hh_i, Mh, deparse(tabakali_secim), anahtar_ek)), 1, 12)))
  if (file.exists(dosya)) return(readRDS(dosya))
  hesap <- function(Wm, bler) {
    WY <- Wm * yy
    out <- rbindlist(lapply(names(skorlar), function(st) {
      fl <- tabakali_secim(skorlar[[st]], Wm, kapasiteler, tabakalar[[st]])
      if (length(kapasiteler) == 1L) fl <- list(fl)
      rbindlist(lapply(seq_along(kapasiteler), function(k) data.table(b = bler, strateji = st, c = kapasiteler[k], yakalanan = colSums(fl[[k]] * WY))))
    }))
    list(egri = out, toplam = data.table(b = bler, toplam = colSums(Wm), pozitif = colSums(WY)))
  }
  nokta <- hesap(matrix(w, ncol = 1L), 0L)
  parcalar <- split(seq_len(B_boot), ceiling(seq_len(B_boot) / parca))
  plan(multisession, workers = isci)
  on.exit(plan(sequential), add = TRUE)
  girdiler <- lapply(parcalar, function(cols) list(cols = cols, Wm = w * Mh[hh_i, cols, drop = FALSE]))
  bs <- future_map(girdiler, function(x) hesap(x$Wm, x$cols), .options = furrr_options(seed = NULL, scheduling = Inf, packages = "data.table"))
  plan(sequential)
  sonuc <- list(egri = rbind(nokta$egri, rbindlist(lapply(bs, `[[`, "egri"))), toplam = rbind(nokta$toplam, rbindlist(lapply(bs, `[[`, "toplam"))))
  sonuc$egri <- merge(sonuc$egri, sonuc$toplam, by = "b")
  sonuc$egri[, D := 1000 * yakalanan / toplam]
  saveRDS(sonuc, dosya)
  sonuc
}

fark_ozeti <- function(egri, karsitliklar) {
  rbindlist(lapply(karsitliklar, function(k) {
    x <- merge(egri[strateji == k[1], .(b, c, D1 = D)], egri[strateji == k[2], .(b, c, D0 = D)], by = c("b", "c"))
    x[, fark := D1 - D0]
    x[, .(karsilastirma = paste(k[1], "−", k[2]), tahmin = fark[b == 0], alt = alt(fark[b > 0]), ust = ust(fark[b > 0]), b_medyan = median(fark[b > 0]), B = sum(b > 0)), by = c]
  }))
}

auc_boot <- function(skorlar, yy, anahtar_ek, parca = 200L) {
  dosya <- file.path(rev1_onbellek, sprintf("auc_boot_%s.rds", substr(rlang::hash(list(skorlar, yy, w, hh_i, Mh, deparse(auc_agirlikli), anahtar_ek)), 1, 12)))
  if (file.exists(dosya)) return(readRDS(dosya))
  nokta <- data.table(b = 0L, as.data.table(lapply(skorlar, function(s) auc_agirlikli(s, yy, w))))
  parcalar <- split(seq_len(B_boot), ceiling(seq_len(B_boot) / parca))
  bs <- rbindlist(lapply(parcalar, function(cols) {
    Wm <- w * Mh[hh_i, cols, drop = FALSE]
    data.table(b = cols, as.data.table(lapply(skorlar, function(s) auc_agirlikli(s, yy, Wm))))
  }))
  sonuc <- rbind(nokta, bs)
  saveRDS(sonuc, dosya)
  sonuc
}

auc_fark_ozeti <- function(ab, karsitliklar) {
  rbindlist(lapply(karsitliklar, function(k) {
    f <- ab[[k[1]]] - ab[[k[2]]]
    data.table(karsilastirma = paste(k[1], "−", k[2]), tahmin = f[ab$b == 0], alt = alt(f[ab$b > 0]), ust = ust(f[ab$b > 0]), b_medyan = median(f[ab$b > 0]))
  }))
}

agirlikli_kor <- function(x, z, ww) {
  mx <- sum(ww * x) / sum(ww)
  mz <- sum(ww * z) / sum(ww)
  sum(ww * (x - mx) * (z - mz)) / sqrt(sum(ww * (x - mx)^2) * sum(ww * (z - mz)^2))
}

kucuk_hucre <- function(n, deger) fifelse(n < 20, NA_real_, deger)
