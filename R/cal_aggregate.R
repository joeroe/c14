# cal_aggregate.R
# Functions for aggregating calibrated radiocarbon dates and other calendar
# probability distributions

#' Common age range for a cal vector
#'
#' Derives the age range that covers all elements of a [cal] vector.
#'
#' @param x A [cal] vector.
#' @param resolution Numeric. Resolution of the age sequence in years. Default: 1.
#'
#' @return A numeric vector of ages spanning the common range of `x`.
#'
#' @noRd
#' @keywords internal
cal_age_common <- function(x, resolution = 1) {
  dists <- cal_dist(x)
  cal_dist_age_common(dists, resolution = resolution)
}

#' Sum calendar probability distributions
#'
#' Aggregates a vector of calendar probability distributions (such as calibrated
#' radiocarbon dates) by summing them over a given range of ages.
#'
#' @param x A [cal] vector of calendar probability distributions.
#' @param range Range of ages over which to sum. Defaults to the maximum range
#'   of `x` at native resolution.
#' @param normalise Whether to normalise the summed distribution to sum to 1.
#'   The default is not to normalise.
#' @param ... Not used
#'
#' @return The summed probability distribution as a `cal_dist` vector of length 1.
#'
#' @family functions for aggregating calendar probability distributions
#' @export
#'
#' @examples
#' shub1_cal <- c14_calibrate(shub1_c14$c14_age, shub1_c14$c14_error)
#' cal_sum(shub1_cal)
cal_sum <- function(x, range = NULL, normalise = FALSE, ...) {
  if (is.null(range)) range <- cal_age_common(x)
  dists <- cal_dist(x, at = range)

  pdens_mat <- do.call(rbind, cal_dist_pdens(dists))
  pdens_sum <- colSums(pdens_mat, na.rm = TRUE)
  if (isTRUE(normalise)) pdens_sum <- pdens_sum / sum(pdens_sum, na.rm = TRUE)

  cal_dist(data.frame(age = range, pdens = pdens_sum))
}

#' @rdname cal_sum
#' @export
sum.c14_cal <- function(x, ..., normalise = FALSE) {
  cal_sum(x, normalise = normalise, ...)
}

#' Kernel density estimation of calendar probability distributions
#'
#' Aggregates calibrated radiocarbon dates and other calendar probability
#' distributions using the composite kernel density estimate (cKDE) method
#' method \insertCite{Brown2017}{c14}. This involves estimating the density of
#' a set of dates by repeatedly computing the kernel density estimate of a
#' random sample of ages drawn from their probability distributions.
#'
#' `cal_density(..., bootstrap = TRUE)` performs composite kernel density
#' estimation with bootstrapping \insertCite{McLaughlin2019}{c14}, where
#' sampling error. `x` is estimated by randomly resampling `x` before each KDE
#' calculation.
#'
#' @param x A [cal] vector of calendar probability distributions.
#' @param bw Kernel bandwidth size passed to [stats::density()]. Can be either
#'   an integer value or a character selection rule, but the latter will likely
#'   result in a different bandwidth being applied to each bootstrapped sample
#'   and therefore should be avoided. Default: `30` (years).
#' @param ... Further arguments passed to [stats::density()].
#' @param times Number of bootstrap samples to generate. The default of `25` is
#'   suitable for testing but should be set much higher in practice.
#' @param bootstrap If `TRUE` (the default), randomly resamples with replacement
#' from `x` before each KDE calculation.
#' @param strata If not `NULL`, KDEs will be weighted to ensure equal
#' representation of classes specified by a factor or character vector. If
#' `bootstrap = TRUE`, bootstrap samples are generated using stratified
#' resampling of the same classes.
#'
#' @details
#' See \insertCite{McLaughlin2019;textual}{c14} and
#' \insertCite{Crema2022;textual}{c14} for discussions of bandwidth selection.
#'
#' @return
#' The result as a data frame or [tibble::tibble] with three columns: `age`
#' (interpolated to common range of `x`), `.estimate` (mean of the bootstrapped
#' KDEs), and `.error` (standard error of the bootstrapped KDEs).
#'
#' @references \insertAllCited{}
#'
#' @family functions for aggregating calendar probability distributions
#' @export
#'
#' @examples
#' data(shub1_c14)
#' shub1_cal <- c14_calibrate(shub1_c14$c14_age, shub1_c14$c14_error)
#' cal_density(shub1_cal)
#'
#' # Stratify and weight bootstrap estimation by phase
#' cal_density(shub1_cal, strata = shub1_c14$phase)
cal_density <- function(x, bw = 30, ..., times = 25, bootstrap = TRUE, strata = NULL) {
  # TODO: guard against character argument to bw?

  valid <- !is.na(x)
  x <- x[valid]
  if (!is.null(strata)) strata <- strata[valid]

  if (length(x) == 0) {
    return(tibble::tibble(
      age = era::yr(numeric(), era::yr_era(cal_c14_curve(x)$cal_age)),
      .estimate = numeric(),
      .error = numeric()
    ))
  }

  # Sampling
  samplers <- purrr::map(x, cal_sample)
  if (isTRUE(bootstrap)) {
    boot_indices <- cal_bootstraps(x, times = times, strata = strata)
    age_sample <- purrr::map(boot_indices, function(idx) {
      samples <- purrr::map(idx, \(i) samplers[[i]](1))
      do.call(c, samples)
    })
  }
  else {
    age_sample <- purrr::map(samplers, \(f) f(times))
    age_sample <- do.call(c, age_sample)
  }

  # Weights
  if (is.null(strata)) weights <- NULL
  else {
    weights <- purrr::list_c(purrr::map(split(x, strata), function(y, n) {
     rep(length(y) / n, length(y))
    }, n = length(x)))
  }

  # Density estimation
  age_grid <- cal_age_common(x)
  if (isTRUE(bootstrap) && !is.null(strata)) {
    # Reorder weights according to bootstrap indices for each iteration
    kdes <- purrr::map2(age_sample, boot_indices, function(ages, idx) {
      boot_weights <- weights[idx]
      boot_weights <- boot_weights / sum(boot_weights)
      stats::density(ages, bw = bw, weights = boot_weights,
                     from = min(age_grid), to = max(age_grid), ...)
    })
  } else {
    kdes <- purrr::map(age_sample, stats::density, bw = bw, weights = weights,
                       from = min(age_grid), to = max(age_grid), ...)
  }

  # Combine results
  x <- kdes[[1]]$x # TODO: is it always safe to assume x are all equal?
  y <- do.call(rbind, purrr::map(kdes, "y")) # to matrix for faster calculations
  tibble::tibble(
    age = age_grid,
    .estimate = stats::approx(x, colMeans(y, na.rm = TRUE), xout = age_grid)$y,
    .error = stats::approx(x, apply(y, 2, stats::sd, na.rm = TRUE),
                           xout = age_grid)$y
  )
}

#' @rdname cal_density
#' @export
density.c14_cal <- function(x, ...) {
  cal_density(x, ...)
}

#' Vectorised sampling from calendar probability distributions
#'
#' @param x A [cal] vector of calendar probability distributions.
#' @param times Number of samples to draw from each distribution.
#'
#' @return A list of numeric vectors, one per element of `x`.
#'
#' @noRd
#' @keywords internal
cal_sample_vec <- function(x, times) {
  samplers <- purrr::map(x, cal_sample)
  purrr::map(samplers, \(f) f(times))
}

#' Bootstrap indices for calendar probability distributions
#'
#' @param x A [cal] vector of calendar probability distributions.
#' @param times Number of resamples to generate. Default: `25`.
#' @param strata Factor or character vector of classes for stratified
#' resampling. When not `NULL`, the generated bootstrap sample will have the
#' same number of elements in each class as the original sample.
#'
#' @return A list of integer vectors, each of length `length(x)`, giving the
#'   indices of `x` included in each bootstrap sample.
#'
#' @noRd
#' @keywords internal
cal_bootstraps <- function(x, times = 25, strata = NULL) {
  if (is.null(strata)) {
    indices <- rep(list(seq_along(x)), times)
    lapply(indices, sample, replace = TRUE)
  } else {
    strata <- as.factor(strata)
    strata_indices <- split(seq_along(x), strata)
    replicate(
      times,
      unlist(lapply(strata_indices, \(idx) sample(idx, size = length(idx), replace = TRUE))),
      simplify = FALSE
    )
  }
}
