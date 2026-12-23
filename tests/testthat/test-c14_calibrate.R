test_that("c14_calibrate() returns a cal vector of length 1", {
  x <- c14_calibrate(1000, 30)
  expect_s3_class(x, "c14_cal")
  expect_equal(vec_size(x), 1)
})

test_that("c14_calibrate() returns a cal vector of length 2", {
  x <- c14_calibrate(c(1000, 2000), c(10, 20))
  expect_s3_class(x, "c14_cal")
  expect_equal(vec_size(x), 2)
})

test_that("c14_calibrate() uses the specified curve", {
  x <- c14_calibrate(1000, 30, SHCal20)
  expect_s3_class(cal_c14_curve(x), "c14_curve")
  expect_equal(c14_curve_name(cal_c14_curve(x)), "SHCal20")
})

test_that("c14_calibrate() errors with non-numeric age", {
  expect_error(c14_calibrate("a", 30), "numeric")
})

test_that("c14_calibrate() errors with negative error", {
  expect_error(c14_calibrate(1000, -10), "positive")
})

test_that("c14_calibrate() errors when curve is a string", {
  expect_error(c14_calibrate(1000, 30, "IntCal20"), "c14_curve")
})

test_that("c14_calibrate() warns and returns NA for out-of-range ages", {
  expect_warning(x80 <- c14_calibrate(80000, 100), class = "c14_age_out_of_range")
  expect_warning(x85 <- c14_calibrate(85000, 100), class = "c14_age_out_of_range")
  expect_warning(x90 <- c14_calibrate(90000, 100), class = "c14_age_out_of_range")
  expect_warning(x_young <- c14_calibrate(-5000, 100), class = "c14_age_out_of_range")

  expect_true(is.na(x80))
  expect_true(is.na(x85))
  expect_true(is.na(x90))
  expect_true(is.na(x_young))
  expect_equal(format(x80), NA_character_)
  expect_equal(format(x90), NA_character_)
})

test_that("c14_calibrate() returns NA silently for NA inputs", {
  expect_no_warning(x_age_na <- c14_calibrate(NA_real_, 100))
  expect_no_warning(x_err_na <- c14_calibrate(1000, NA_real_))
  expect_true(is.na(x_age_na))
  expect_true(is.na(x_err_na))
})

test_that("out-of-range NA elements work with downstream summary and aggregation functions", {
  expect_warning(
    x <- c14_calibrate(c(1000, 80000, 2000), c(30, 100, 40)),
    class = "c14_age_out_of_range"
  )

  expect_equal(is.na(x), c(FALSE, TRUE, FALSE))
  expect_equal(is.na(format(x)), c(FALSE, TRUE, FALSE))
  expect_equal(is.na(format(cal_dist(x))), c(FALSE, TRUE, FALSE))
  expect_equal(is.na(cal_mode(x, quiet = TRUE)), c(FALSE, TRUE, FALSE))
  expect_equal(is.na(cal_median(x)), c(FALSE, TRUE, FALSE))
  expect_equal(is.na(cal_mean(x)), c(FALSE, TRUE, FALSE))
  expect_equal(is.na(cal_probability(x, 900, 1000)), c(FALSE, TRUE, FALSE))

  hdi <- cal_hdi(x)
  expect_length(hdi, 3)
  expect_true(all(is.na(hdi[[2]])))

  hdr <- cal_hdr(x)
  expect_length(hdr, 3)
  expect_true(all(is.na(hdr[[2]][[1]])))

  expect_s3_class(cal_sum(x), "c14_cal_dist")
  expect_s3_class(cal_density(x), "tbl_df")

  pdf(NULL)
  on.exit(dev.off())
  expect_invisible(plot(x))
})

test_that("cal_dist() handles plain numeric or integer `at` with all-NA and mixed cal vectors", {
  x_na <- c14_calibrate(NA_real_, 30)
  expect_warning(
    x_mix <- c14_calibrate(c(1000, 80000), c(30, 100)),
    class = "c14_age_out_of_range"
  )

  d_na <- cal_dist(x_na, at = 1000:1010)
  expect_equal(is.na(format(d_na)), TRUE)
  expect_no_error(capture.output(print(d_na)))
  expect_no_error(capture.output(print(tibble::tibble(d = d_na))))
  expect_identical(cal_dist_age_min(d_na), 1000L)
  expect_identical(cal_dist_age_max(d_na), 1010L)
  expect_identical(cal_hdi_single(d_na[[1]]), c(NA_integer_, NA_integer_))
  expect_identical(cal_hdr_single(d_na[[1]]), list(c(NA_integer_, NA_integer_)))

  d_empty_plain <- cal_dist(list(data.frame(age = integer(), pdens = numeric())))
  expect_identical(cal_dist_age_min(d_empty_plain), NA_integer_)
  expect_identical(cal_dist_age_max(d_empty_plain), NA_integer_)
  expect_identical(cal_dist_age_common(d_empty_plain), integer())

  d_mix <- cal_dist(x_mix, at = 1000:1010)
  expect_equal(is.na(format(d_mix)), c(FALSE, TRUE))
  expect_no_error(capture.output(print(d_mix)))
  expect_no_error(capture.output(print(tibble::tibble(d = d_mix))))

  sampler <- cal_sample(x_na)
  expect_equal(is.na(sampler(3)), rep(TRUE, 3))
})
