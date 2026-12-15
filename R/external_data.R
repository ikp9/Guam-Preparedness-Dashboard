# Public sources only. Bulk DHC files avoid the Census API-key requirement.
census_root <- 'https://www2.census.gov/programs-surveys/decennial/2020/'
external_urls <- c(
  dhc = paste0(census_root, 'data/island-areas/guam/demographic-and-housing-characteristics-file/gu2020.dhc.zip'),
  matrix = paste0(census_root, 'technical-documentation/island-areas-tech-docs/dhc/2020-iac-dhc-guam-table-matrix.xlsx'),
  geography = paste0(census_root, 'technical-documentation/island-areas-tech-docs/dhc/2020-iac-dhc-geographic-header-record-as-cnmi-guam.xlsx'),
  boundaries = 'https://www2.census.gov/geo/tiger/GENZ2020/shp/cb_2020_66_cousub_500k.zip',
  spc_grid = 'https://pacificdata.org/data/dataset/e8f78001-4585-49e7-b4d7-04e549fa9e35/resource/bd2407f0-1813-49c4-8977-507009a7769c/download/gum_pop_grid_2020.tif',
  spc_readme = 'https://pacificdata.org/data/dataset/e8f78001-4585-49e7-b4d7-04e549fa9e35/resource/03710e76-2ef4-4167-8600-2f94b692a105/download/gum_pop_grid_2020_readme.txt'
)

download_cached <- function(url, path, refresh = FALSE) {
  if (file.exists(path) && !refresh) return(path)
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, '.download')
  on.exit(unlink(tmp), add = TRUE)
  status <- download.file(url, tmp, mode = 'wb', quiet = TRUE, method = 'libcurl')
  if (status != 0 || file.info(tmp)$size == 0) stop('Download failed: ', url)
  file.copy(tmp, path, overwrite = TRUE)
  path
}

read_pipe <- function(path) read.delim(path, sep = '|', header = FALSE,
  colClasses = 'character', quote = '', comment.char = '', na.strings = c('', '.'),
  check.names = FALSE, fileEncoding = 'latin1')

prepare_census <- function(directory, refresh = FALSE) {
  raw <- file.path(directory, 'raw'); dir.create(raw, recursive = TRUE, showWarnings = FALSE)
  paths <- c(dhc = file.path(raw, 'gu2020.dhc.zip'), matrix = file.path(raw, 'matrix.xlsx'),
             geography = file.path(raw, 'geo_layout.xlsx'), boundaries = file.path(raw, 'boundaries.zip'))
  for (n in names(paths)) download_cached(external_urls[[n]], paths[[n]], refresh)
  unzip(paths[['dhc']], exdir = file.path(raw, 'dhc'))
  unzip(paths[['boundaries']], exdir = file.path(raw, 'boundaries'))
  layout <- readxl::read_excel(paths[['geography']], col_names = FALSE, col_types = 'text', .name_repair = 'minimal')
  fields <- layout[[2]][!is.na(suppressWarnings(as.numeric(layout[[3]])))]
  geo <- read_pipe(file.path(raw, 'dhc', 'gugeo2020.dhc'))
  stopifnot(ncol(geo) == length(fields)); names(geo) <- fields
  geo <- geo[geo$SUMLEV == '060' & geo$GEOCOMP == '00' & geo$GEOVAR == '00' & geo$CHARITER == '000' & geo$COUSUB != '00000', ]
  stopifnot(nrow(geo) == 19, !anyDuplicated(geo$GEOCODE))

  matrix <- readxl::read_excel(paths[['matrix']], sheet = 'All Other Tables Matrixes',
    col_names = FALSE, col_types = 'text', .name_repair = 'minimal')
  dict <- data.frame(table = matrix[[2]], label = matrix[[3]], variable = matrix[[4]],
                     segment = suppressWarnings(as.integer(matrix[[5]])))
  dict <- dict[!is.na(dict$variable) & grepl('^[PH][A-Z]*[0-9]+$', dict$variable) & !is.na(dict$segment), ]
  # Matrix order within each segment is the published order of data columns.
  dict$column <- ave(seq_len(nrow(dict)), dict$segment, FUN = seq_along) + 5L
  wanted <- c('P0010001', 'HBG0010001', 'HBG0010006', 'HBG0010007', 'HBG0010008',
              'HBG0260001', 'HBG0260003', 'HBG0260010', 'PBG0730001', 'PBG0730002',
              'PCT0020001', 'PCT0020003', 'PCT0020004', 'PCT0020005', 'PCT0020006',
              'PCT0020027', 'PCT0020028', 'PCT0020029', 'PCT0020030')
  stopifnot(all(wanted %in% dict$variable))
  out <- data.frame(geoid = geo$GEOCODE, municipality = sub(' municipality.*$', '', geo$NAME),
                    land_km2 = as.numeric(geo$AREALAND)/1e6)
  for (segment in unique(dict$segment[dict$variable %in% wanted])) {
    tab <- read_pipe(file.path(raw, 'dhc', sprintf('gu%05d2020.dhc', segment)))
    match_rows <- match(geo$LOGRECNO, tab[[5]])
    stopifnot(!anyNA(match_rows))
    spec <- dict[dict$segment == segment & dict$variable %in% wanted, ]
    for (i in seq_len(nrow(spec))) {
      value <- suppressWarnings(as.numeric(tab[[spec$column[i]]][match_rows]))
      value[value < 0] <- NA_real_ # Census special/suppressed values remain missing.
      out[[spec$variable[i]]] <- value
    }
  }
  pct <- function(n, d) ifelse(is.na(d) | d <= 0, NA_real_, 100*n/d)
  out$population <- out$P0010001
  out$density <- out$population/out$land_km2
  out$large_households_n <- out$HBG0010006 + out$HBG0010007 + out$HBG0010008
  out$large_households_pct <- pct(out$large_households_n, out$HBG0010001)
  out$no_vehicle_n <- out$HBG0260003 + out$HBG0260010
  out$no_vehicle_pct <- pct(out$no_vehicle_n, out$HBG0260001)
  out$poverty_pct <- pct(out$PBG0730002, out$PBG0730001)
  child_vars <- sprintf('PCT002%04d', c(3:6,27:30))
  out$children_households_n <- rowSums(out[child_vars], na.rm = FALSE)
  out$children_households_pct <- pct(out$children_households_n, out$PCT0020001)
  stopifnot(sum(out$population) == 153836)
  write.csv(out, file.path(directory, 'census_municipalities_2020.csv'), row.names = FALSE, na = '')
  write.csv(dict[dict$variable %in% wanted, ], file.path(directory, 'census_variables.csv'), row.names = FALSE)
  shp <- list.files(file.path(raw, 'boundaries'), '\\.shp$', full.names = TRUE)
  boundaries <- sf::st_transform(sf::st_read(shp, quiet = TRUE), 4326)
  boundaries <- boundaries[match(out$geoid, boundaries$GEOID), c('GEOID', 'NAME')]
  stopifnot(nrow(boundaries) == 19, !anyNA(boundaries$GEOID), all(sf::st_is_valid(boundaries)))
  names(boundaries)[1:2] <- c('geoid', 'name')
  sf::st_write(boundaries, file.path(directory, 'municipalities_2020.geojson'), delete_dsn = TRUE, quiet = TRUE)
  invisible(out)
}

prepare_external <- function(directory, refresh = FALSE) {
  dir.create(directory, recursive = TRUE, showWarnings = FALSE)
  prepare_census(directory, refresh)
  for (n in c('spc_grid','spc_readme')) {
    dest <- file.path(directory, if (n == 'spc_grid') 'spc_population_2020.tif' else 'spc_population_README.txt')
    tryCatch(download_cached(external_urls[[n]], dest, refresh), error = function(e)
      warning('SPC download unavailable. Keep an existing cache or download this public resource manually: ', external_urls[[n]]))
  }
  if (file.exists(file.path(directory, 'spc_population_2020.tif'))) {
    grid <- terra::rast(file.path(directory, 'spc_population_2020.tif'))
    stopifnot(terra::ncell(grid) > 0, terra::xmin(grid) > 100 || !terra::is.lonlat(grid))
  }
  files <- c('census_municipalities_2020.csv','municipalities_2020.geojson','spc_population_2020.tif')
  available <- file.exists(file.path(directory, files))
  write.csv(data.frame(file = files[available], md5 = unname(tools::md5sum(file.path(directory, files[available]))),
    processed_utc = format(Sys.time(), tz = 'UTC', usetz = TRUE)), file.path(directory,'cache_manifest.csv'), row.names = FALSE)
  raw_files <- c(dhc='raw/gu2020.dhc.zip',matrix='raw/matrix.xlsx',geography='raw/geo_layout.xlsx',
    boundaries='raw/boundaries.zip',spc_grid='spc_population_2020.tif',spc_readme='spc_population_README.txt')
  present <- file.exists(file.path(directory,raw_files))
  write.csv(data.frame(source=names(raw_files)[present],url=unname(external_urls[names(raw_files)[present]]),
    local_file=unname(raw_files[present]),
    file_modified_utc=format(file.info(file.path(directory,raw_files[present]))$mtime,tz='UTC',usetz=TRUE),
    md5=unname(tools::md5sum(file.path(directory,raw_files[present])))),
    file.path(directory,'public_source_manifest.csv'),row.names=FALSE)
}
