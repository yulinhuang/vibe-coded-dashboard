# Quarto + R + Observable JS dashboard (synthetic data)

```
R/generate_data.R   # simulates the data with R -> data/*.csv
dashboard.qmd       # Quarto dashboard: R loads the CSVs, ojs_define() hands them to OJS
data/               # generated CSVs
```

## Run

```bash
Rscript R/generate_data.R        # (optional: dashboard.qmd runs it if the CSVs are missing)
quarto preview dashboard.qmd     # live preview
quarto render  dashboard.qmd     # -> dashboard.html
```

Open `dashboard.html` through a web server (e.g. `quarto preview`): OJS will not run from `file://`.

## What's inside

* **Sidebar filters** (Observable Inputs): regions, date range, product for the histogram
* **KPI tiles**: revenue, orders, ad spend, revenue per ad dollar
* **Line**: monthly revenue by region
* **Scatter**: daily ad spend vs revenue, with a regression line per region
* **Bar**: revenue by product
* **Histogram**: order-value distribution (log x-axis for all products)

All charts use Observable Plot and react to the filters; hover for tooltips.

## Gotchas (Quarto 1.11 dashboards)

* Hidden OJS cells must use `//| output: false`. `include: false` drops the cell entirely.
* Don't write `x = ({ ... })` at the top level of an OJS cell: it comes out undefined.
  Use `x = { return { ... } }`.

## Deploy (GitHub Pages)

`.github/workflows/deploy-pages.yml` renders the dashboard and publishes it to GitHub Pages
on every push to `main` (pushes to other branches do nothing). It can also be started by hand
from the Actions tab, but only on `main`.

One-time setup: in the repo, **Settings → Pages → Build and deployment → Source: GitHub Actions**.
