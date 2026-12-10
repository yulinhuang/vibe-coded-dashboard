# Download the ADEM "Skills required in job vacancies" open data and aggregate it
# into small tables for the dashboard.
# Source: https://data.public.lu/fr/datasets/skills-required-in-adem-job-vacancies/
# Run from the project root:  Rscript R/fetch_data.R [--force]
#
# data/source_versions.json records which upload of each source file the
# aggregates were built from. If the portal still serves the same uploads and
# all aggregates exist, the script stops without downloading anything
# (pass --force to rebuild anyway). The raw files (~670 MB) are cached in data/raw/.

suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
})

api_url <- "https://data.public.lu/api/1/datasets/skills-required-in-adem-job-vacancies/"
raw_dir <- "data/raw"
out_dir <- "data"
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
options(timeout = 3600)

tables     <- c("sectors", "monthly", "canton", "occupation", "n_skills", "skills")
stamp_file <- file.path(out_dir, "source_versions.json")
force      <- "--force" %in% commandArgs(trailingOnly = TRUE)

# 1. Check for new uploads, then download ----------------------------------------
meta <- fromJSON(api_url)
res  <- as.data.table(meta$resources)[tolower(format) == "csv"]
message("Dataset: ", meta$title, " (", nrow(res), " CSV files)")

stamp <- res[order(url), .(url, last_modified, filesize)]
if (!force && file.exists(stamp_file) &&
    all(file.exists(file.path(out_dir, paste0(tables, ".csv")))) &&
    identical(toJSON(stamp), toJSON(as.data.table(fromJSON(stamp_file))))) {
  message("Source unchanged since the last build: nothing to do (use --force to rebuild)")
  quit(save = "no")
}

files <- character()
for (i in seq_len(nrow(res))) {
  # The upload folder (e.g. 20261120-100202) changes with each upload while the
  # file name stays the same, so keep it in the cache name.
  dest <- file.path(raw_dir, paste0(basename(dirname(res$url[i])), "_", basename(res$url[i])))
  if (!file.exists(dest) || file.size(dest) != res$filesize[i]) {
    message("Downloading ", basename(dest), " (", round(res$filesize[i] / 1e6), " MB)")
    download.file(res$url[i], dest, mode = "wb", quiet = TRUE)
  }
  files <- c(files, dest)
}
# Drop cached files from older uploads
unlink(setdiff(list.files(raw_dir, full.names = TRUE), files))

# 2. Read ------------------------------------------------------------------------
cols <- c("vacancy_id", "skill", "positions", "month", "year", "canton",
          "occupation_code", "occupation_label", "nace_code", "nace_label")
dt <- rbindlist(lapply(files, fread, select = cols, encoding = "UTF-8",
                       colClasses = list(character = c("vacancy_id", "nace_code"))))
dt[skill == "", skill := NA_character_]
dt[canton %in% c("", "Non précisé") | is.na(canton), canton := "Unknown"]
# Missing sector codes join the dataset's own "X = INCONNU" (unknown) code
dt[nace_code %in% c("", "X") | is.na(nace_code), `:=`(nace_code = "X", nace_label = "Unknown")]
dt[occupation_label == "" | is.na(occupation_label), occupation_label := "Unknown"]
message("Read ", format(nrow(dt), big.mark = ","), " vacancy-skill rows")

# One row per vacancy (attributes are repeated on every skill row)
vac <- dt[, .(positions = first(positions), month = first(month), year = first(year),
              canton = first(canton), occupation_label = first(occupation_label),
              nace_code = first(nace_code), nace_label = first(nace_label),
              n_skills = sum(!is.na(skill))),
          by = vacancy_id]
message("Distinct vacancies: ", format(nrow(vac), big.mark = ","))

# Distinct vacancy x skill pairs, with the vacancy's year and sector
vs <- unique(dt[!is.na(skill), .(vacancy_id, skill, year, nace_code)])
rm(dt); invisible(gc())

# 3. Aggregate -------------------------------------------------------------------
# Every table is broken down by year and NACE sector so the dashboard can filter.

# Some codes may carry several labels: keep the most frequent one
sectors <- vac[, .N, by = .(nace_code, nace_label)][order(-N)][!duplicated(nace_code)][
  order(nace_code), .(nace_code, nace_label)]
# Short English names for the charts (NACE Rev. 2 sections, as grouped by ADEM)
short_names <- c(
  "A + B + C" = "Agriculture, mining & manufacturing", "D + E" = "Energy, water & waste",
  "F" = "Construction", "G" = "Wholesale & retail trade", "H" = "Transport & storage",
  "I" = "Accommodation & food", "J" = "Information & communication",
  "K" = "Finance & insurance", "L" = "Real estate",
  "M" = "Professional, scientific & technical", "N" = "Administrative & support",
  "O" = "Public administration", "P" = "Education", "Q" = "Health & social work",
  "R" = "Arts & recreation", "S + T" = "Other services & households",
  "U" = "Extraterritorial organisations", "X" = "Unknown")
sectors[, nace_short := fifelse(nace_code %in% names(short_names),
                                short_names[nace_code], nace_label)]

monthly <- vac[, .(vacancies = .N, positions = sum(positions, na.rm = TRUE)),
               by = .(year, month, nace_code)][order(year, month, nace_code)]

canton <- vac[, .(vacancies = .N, positions = sum(positions, na.rm = TRUE)),
              by = .(year, canton, nace_code)]

top_occ <- vac[occupation_label != "Unknown", .N, by = occupation_label][order(-N)][1:40, occupation_label]
occupation <- vac[occupation_label %in% top_occ, .(vacancies = .N),
                  by = .(year, occupation_label, nace_code)]

n_skills <- vac[, .(vacancies = .N), by = .(year, nace_code,
                                           n_skills = pmin(n_skills, 40L))]

# Top skills overall: keep the 150 most frequent to keep the table small
top_sk <- vs[, .N, by = skill][order(-N)][1:150, skill]
skills <- vs[skill %in% top_sk, .(vacancies = .N), by = .(year, nace_code, skill)]

fwrite(sectors,    file.path(out_dir, "sectors.csv"))
fwrite(monthly,    file.path(out_dir, "monthly.csv"))
fwrite(canton,     file.path(out_dir, "canton.csv"))
fwrite(occupation, file.path(out_dir, "occupation.csv"))
fwrite(n_skills,   file.path(out_dir, "n_skills.csv"))
fwrite(skills,     file.path(out_dir, "skills.csv"))

write_json(stamp, stamp_file, pretty = TRUE)

message("Wrote aggregates to ", out_dir, "/: ", paste(tables, collapse = ", "))
