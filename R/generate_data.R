# Generate synthetic sales data for the dashboard
# Run from the project root:  Rscript R/generate_data.R

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readr)
})

set.seed(42)

dates    <- seq(as.Date("2025-01-01"), as.Date("2026-11-30"), by = "day")
regions  <- c("North", "South", "West")
products <- c("Laptops", "Phones", "Tablets", "Accessories", "Monitors")

region_base   <- c(North = 120, South = 90, West = 150)   # baseline daily orders
product_price <- c(Laptops = 950, Phones = 620, Tablets = 410,
                   Accessories = 45, Monitors = 260)
product_share <- c(Laptops = 0.18, Phones = 0.30, Tablets = 0.12,
                   Accessories = 0.28, Monitors = 0.12)

# One row per day x region: orders, ad spend, revenue -------------------------
daily <- expand_grid(date = dates, region = regions) |>
  mutate(
    t          = as.numeric(date - min(date)),
    trend      = 1 + t / 1500,                                   # slow growth
    doy        = as.numeric(format(date, "%j")),
    season     = 1 + 0.25 * cos(2 * pi * doy / 365),             # peaks in winter
    weekend    = ifelse(format(date, "%u") %in% c("6", "7"), 1.20, 1),
    ad_spend   = round(rgamma(n(), shape = 6, rate = 6 / (400 * trend)), 2),
    orders     = rpois(n(), region_base[region] * trend * season * weekend *
                         (1 + ad_spend / 4000)),
    avg_basket = rnorm(n(), 330, 25),
    revenue    = round(orders * avg_basket, 2)
  ) |>
  select(date, region, orders, ad_spend, revenue)

# Individual orders (sampled) for the histogram + product breakdown -----------
orders <- daily |>
  slice_sample(prop = 0.15) |>
  rowwise() |>
  reframe(
    date    = date,
    region  = region,
    product = sample(products, size = min(orders, 25), replace = TRUE,
                     prob = product_share)
  ) |>
  mutate(
    quantity    = rpois(n(), 1.3) + 1L,
    unit_price  = product_price[product] * exp(rnorm(n(), 0, 0.15)),
    order_value = round(quantity * unit_price, 2)
  ) |>
  select(date, region, product, quantity, order_value)

dir.create("data", showWarnings = FALSE)
write_csv(daily,  "data/daily_sales.csv")
write_csv(orders, "data/orders.csv")

message("Wrote data/daily_sales.csv (", nrow(daily), " rows) and data/orders.csv (",
        nrow(orders), " rows)")
