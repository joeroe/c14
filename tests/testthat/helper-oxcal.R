# Mock objects returned by oxcAAR, without requiring an OxCal installation

# Mock an oxcAARCalibratedDatesList, as returned by oxcAAR::oxcalCalibrate()
mock_oxcAAR_dates_list <- function(names) {
  dates <- purrr::map(names, mock_oxcAAR_date)
  names(dates) <- names
  structure(dates, class = c("list", "oxcAARCalibratedDatesList"))
}

# Mock an oxcAARCalibratedDate, as returned by oxcAAR::oxcalCalibrate()
mock_oxcAAR_date <- function(name, posterior_probabilities = NA) {
  oxcAAR::oxcAARCalibratedDate(
    name = name,
    type = "R_Date",
    bp = 1000,
    std = 30,
    cal_curve = "intcal20",
    sigma_ranges = NA,
    raw_probabilities = mock_oxcAAR_probabilities(),
    posterior_probabilities = posterior_probabilities
  )
}

# Mock a raw probabilities data frame, as produced by oxcAAR internally
mock_oxcAAR_probabilities <- function() {
  dates <- seq(900, 1100, by = 1)
  probabilities <- dnorm(dates, mean = 1000, sd = 30)
  data.frame(dates = dates, probabilities = probabilities / sum(probabilities))
}
