# Quarto + R + Observable JS dashboard: skills in ADEM job vacancies

Data: [Skills required in ADEM job vacancies](https://data.public.lu/fr/datasets/skills-required-in-adem-job-vacancies/)
(ADEM, Luxembourg's public employment service, via data.public.lu). One row per vacancy x skill,
for vacancies published from 2015 to now; skills are detected in the ad text and mapped to ESCO.

```
R/fetch_data.R             # downloads the CSVs (~670 MB, cached in data/raw/) -> small aggregates
dashboard.qmd              # Quarto dashboard: R loads the aggregates, ojs_define() hands them to OJS
data/*.csv                 # aggregates (~1.3 MB), committed
data/source_versions.json  # which upload of each source file the aggregates come from
data/raw/                  # downloaded files (not committed)
```

## Run

```bash
Rscript R/fetch_data.R           # optional: refresh the data (no-op if the source is unchanged; --force to rebuild)
quarto preview dashboard.qmd     # live preview
quarto render  dashboard.qmd     # -> dashboard.html
```

A refresh downloads ~670 MB and takes under a minute to aggregate.
Open `dashboard.html` through a web server (e.g. `quarto preview`): OJS will not run from `file://`.

## What's inside

* **Sidebar filters**: year range, NACE sector, skills to compare over time
* **Overview**: key figures; vacancies per month (the last ~3 months are incomplete and drawn dashed);
  vacancies by sector, canton and occupation
* **Skills**: top 20 skills as a share of vacancies; share of vacancies requiring chosen skills per year
  (defaults to English / French / German); number of skills detected per vacancy

Aggregates are by year x sector, so every chart reacts to the filters. Only the 150 most frequent
skills and 40 most frequent occupations are kept.

## Caveats

* Open ads are not published, and ads usually stay open ~2 months: recent months are undercounted.
* Skill detection is automatic (fuzzy keyword matching); 16 % of vacancies have no skill detected.
  Luxembourgish is never detected.

## Gotchas (Quarto 1.11 dashboards)

* Hidden OJS cells must use `//| output: false`. `include: false` drops the cell entirely.
* Don't write `x = ({ ... })` at the top level of an OJS cell: it comes out undefined.
  Use `x = { return { ... } }`.

## Deploy (GitHub Pages)

`.github/workflows/deploy-pages.yml` renders the dashboard and publishes it to GitHub Pages
on every push to `main` (pushes to other branches do nothing). It can also be started by hand
from the Actions tab, but only on `main`.

CI never downloads the source data: it renders from the committed aggregates.

## Refresh the data (manual)

```bash
Rscript R/fetch_data.R                      # rebuilds only if data.public.lu has new uploads
git add data/ && git commit -m "Refresh ADEM data" && git push   # the push to main redeploys
```

One-time setup: in the repo, **Settings → Pages → Build and deployment → Source: GitHub Actions**.
