# Guam VPD Preparedness Dashboard

A local R/Shiny workspace for exploring school MMR coverage, historical measles/pertussis records, and Census/SPC context. Built against the supplied mapping guidance and checklist. This is a custom implementation, not the official VFC CAMP tool or a certification that all Component 3 activities are complete.

## Run

Open `Guam-Preparedness-Dashboard.Rproj` in RStudio. From the project directory:

```r
source("scripts/install_packages.R") # first time for each R version
source("scripts/prepare_data.R")     # prepare local workbooks
source("scripts/run_app.R")          # automatically opens http://127.0.0.1:3838
```

You can also open `app.R` and click **Run App** in RStudio. Browser launch is enabled for both entry points. Stop any currently running instance before starting it again.

The public Census and SPC caches are included. To rebuild them from their original public sources:

```r
source("scripts/fetch_external_data.R")
```

The importer uses Census bulk files and the published column layouts, so no Census API key is needed. `Rscript scripts/fetch_external_data.R --refresh` re-downloads them. If Pacific Data Hub blocks automated downloads, the warning identifies the exact public resource to save as `data/external/spc_population_2020.tif`. The app can run without that optional raster. Once cached, uncheck **Use online street basemap** to work offline.

The app is tested on R 4.4.3 and R 4.5.0 (Windows). Local setup and the app use `.Rlibrary/R-<major.minor>/<platform>` plus the active R installation's own library. They exclude the old unversioned `.Rlibrary` and user/site libraries so that all scripts resolve the same dependencies. On Connect Cloud, the app preserves the package library provided by the service. Run setup again after changing R minor versions. The initial R 4.5 package versions are recorded in `docs/package_versions.csv`. The app also works with `shiny::runApp()` after running `source("R/bootstrap.R")`. Keep the working directory at the project root.

### Windows installation: DLL "The specified procedure could not be found"

This can occur when R loads a binary package built for a different R minor version. For example, the original shared project library contained R 4.5 binaries while RStudio was running R 4.4.3. Reinstalling only top-level packages such as `shiny` leaves incompatible dependencies such as `digest` in place.

The current setup isolates package libraries by R version and platform and checks transitive dependencies as well as direct app packages. The old library is preserved but no longer used. Restart RStudio's R session, then run the two `source()` commands below. There is no need to change R versions for the tested R 4.4.3 setup. The project disables automatic restoration of `.RData`; any existing workspace file is preserved.

### Windows installation: "cannot remove prior installation" or DLL "Permission denied"

A running dashboard or another R session can hold package DLLs open. Stop the dashboard and use **Session > Restart R** in RStudio (Ctrl+Shift+F10). Run setup before loading packages:

```r
source("scripts/install_packages.R")
source("scripts/run_app.R")
```

Setup checks direct and transitive dependencies in a separate, short-lived R process, installs only packages that fail that check, and reports their actual load errors. A healthy library does not need reinstalling. If installation is necessary while this R session has packages from the selected project library loaded, setup stops with restart instructions instead of attempting to overwrite DLLs. It does not stop other R processes or delete installation-lock backups automatically. A `00LOCK` folder should only be removed after confirming no installation is active and no needed recovery copy remains. See [R's installation documentation](https://stat.ethz.ch/R-manual/R-devel/library/utils/html/install.packages.html).

## What is included

- Interactive school points, municipal Census context, historical case symbols and an optional SPC population raster.
- Independent layer checkboxes: Census shading is beneath the SPC estimated-residents grid; schools use circles and historical municipal case counts use purple diamonds. The population grid estimates residents per roughly 100 m cell in 2020. Visible layers and their symbols are preserved in exported maps.
- Fixed MMR2 colors in maps and coverage charts: red below 90%, yellow from 90% to below 95%, green from 95% through 100%, and gray for non-reporting schools. School counts, municipality summaries, the chart's dashed line and export notes use a fixed 95% reference.
- School year, municipality and historical disease/year filters; six Census context options.
- Enrollment-weighted coverage, school tables and plots, historical reconciliation, and a source/quality register.
- Downloadable ZIP with an interactive HTML map and its dependencies, three mapping CSVs, unmapped-case reconciliation, analyst notes and methods.
- Reproducible R preparation/download scripts, standard CSV templates, and calculation/integration tests.

The initial school extract has **65 sites, 53 reporting, 22,286 students in reporting schools**, and **95.1% enrollment-weighted two-dose MMR coverage**. This is not island-wide resident coverage. Nineteen reporting schools are below the fixed 95% reference; age/grade composition is unknown. Twelve schools lack usable enrollment/coverage, including Tiyan High School's blank row. The correspondence mentions 11 nonresponding public schools, so that discrepancy needs reconciliation.

The case workbook supplies **16 measles records (2002–03)** and **15 pertussis records (2019 and 2026)**. Ten have unresolved localities: four measles records recorded as Latte Heights and six pertussis records without locality. All are retained in reconciliation. Absence of records does not establish zero cases. The overlapping aggregate sheet is not added.

## Update Guam data

1. Keep original source files in `data/`; edit their paths and source snapshot date in `config.R`. No source workbook is modified by the code.
2. For the current workbook format, retain the sheet/header names. Values in the school vaccination columns are proportions from 0 to 1, not counts. A numeric `1` means 100%. Dashes and blanks remain missing.
3. For future extracts, use the headers in `data/templates/schools.csv` or `data/templates/cases.csv` and set the matching format to `standard_csv` in `config.R`. See `docs/data_dictionary.md`.
4. Run `source("scripts/prepare_data.R")`. Review `data/processed/quality_issues.csv` and the Data quality tab. Restart the app. A stale-data banner appears when the original source-file hashes change after preparation.
5. Run `source("tests/run_tests.R")` for code changes. For setup changes, also run `Rscript --vanilla tests/check_setup.R` in a fresh process. The current fixture reconciliation checks intentionally need updating when the supplied dataset changes. Calculation and synthetic validation checks remain applicable.

Do not combine overlapping WebIZ and school submissions, or overlapping case extracts. Resolve duplicate person-case IDs before import. Name-derived local school IDs in the initial adapter are not NCES identifiers; provide persistent school IDs in future CSVs. For multi-year data use one school/site/cohort per school year, with a documented enrollment denominator. The current app supports one non-overlapping cohort per school ID/year.

## Sources and interpretation

The Census cache includes all **19 municipalities**, using 2020 county-subdivision boundaries and matching GEOIDs. Their population sum is **153,836**. The variables cover large households, vehicle availability, poverty, age structure within households, population and land-area density. Guam is not covered by the ACS; use the Island Areas Census products. Poverty is based on 2019 income, and table universes vary. See [Census Guam products](https://www.census.gov/data/tables/2020/dec/2020-guam.html) and [Census guidance](https://www2.census.gov/programs-surveys/decennial/2020/technical-documentation/island-areas-tech-docs/dhc/2020-iac-dhc-guidance.pdf).

No Guam-specific PopGIS application was identified in the [SPC mapping catalogue](https://sdd.spc.int/mapping). The useful Guam layer is the [SPC modeled 2020 population grid](https://pacificdata.org/data/dataset/gum_population_grid_2020), downloaded from Pacific Data Hub and attributed to SPC Statistics for Development Division under CC BY. Its README states that older district counts, an annual growth assumption and settlement footprints were used. It is not the official 2020 Census enumeration and is never used as a vaccine-coverage denominator.

See `docs/review_and_requirements.md` for the document review, checklist crosswalk, remaining data needs and source decisions. `docs/data_dictionary.md` specifies calculations and universes. `data/source_register.csv` and `data/external/cache_manifest.csv` document provenance.

## Exports and local operation

Use **Download map + data**, or run `source("scripts/export_default.R")` to create the initial offline review package at `output/guam-preparedness-measles.zip`. Unzip the full archive before opening `preparedness_map.html`; keep `map_files/` beside it. The HTML preserves map interaction but is a snapshot of the selected filters. Online basemap tiles require internet if enabled.

The local startup script binds to `127.0.0.1`. For hosted deployment, select `app.R` and manage access through Connect Cloud; the app does not implement its own authentication. Individual case IDs, DOBs, exact dates and narrative notes are never included in prepared dashboard data or exports; municipal aggregate counts can still be small. Raw local workbooks, processed school/case data, temporary review files and exports are excluded from Git. Public Census/SPC caches are versionable. Before any external sharing, apply the program's release rules to the prepared data and exports.

## Posit Connect Cloud

`manifest.json` sits beside `app.R` and captures the runtime files and R package versions. Run `source("scripts/write_manifest.R")` to regenerate it and create `output/guam-connect-cloud.zip`. The ZIP includes the prepared data needed by the app, without raw workbooks or local package libraries. See [DEPLOYMENT.md](DEPLOYMENT.md) for publishing steps and the required prepared-data file that the development `.gitignore` excludes.

## Project structure

| Path | Purpose |
|---|---|
| `app.R`, `www/styles.css` | Shiny interface and styling |
| `config.R` | Input paths, formats, source date and defaults |
| `R/prepare_data.R` | Local import, validation, normalization, aggregation |
| `R/external_data.R` | Reproducible public-data import |
| `R/dashboard.R` | Map, metrics, export helpers |
| `scripts/` | Install, download, prepare, run and export entry points |
| `data/external/` | Public Census/SPC cache and provenance |
| `data/processed/` | Local derived app data and quality checks |
| `data/templates/` | Future input schemas |
| `tests/run_tests.R` | Calculation, actual-input and Shiny integration checks |
