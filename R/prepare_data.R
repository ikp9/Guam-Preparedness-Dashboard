clean_text <- function(x) {
  x <- trimws(as.character(x))
  x[toupper(x) %in% c('', '-', 'N/A', 'NA', 'UNKNOWN', 'NULL')] <- NA_character_
  x
}
number <- function(x) suppressWarnings(as.numeric(clean_text(x)))
key <- function(x) {
  x <- iconv(clean_text(x), to = 'ASCII//TRANSLIT')
  gsub('[^a-z0-9]', '', tolower(x))
}
coordinates <- function(x) {
  x <- clean_text(x)
  value <- suppressWarnings(as.numeric(gsub('[^0-9.\\-]', '', x)))
  value[!is.na(x) & grepl('[SW]', toupper(x))] <- -abs(value[!is.na(x) & grepl('[SW]', toupper(x))])
  value
}
proportion <- function(x, scale = 'proportion') {
  p <- number(gsub('%', '', as.character(x), fixed = TRUE))
  if (scale == 'percent') p <- p / 100
  p[!is.na(p) & (p < 0 | p > 1)] <- NA_real_
  p
}
weighted_coverage <- function(p, n) {
  keep <- is.finite(p) & p >= 0 & p <= 1 & is.finite(n) & n > 0
  if (!any(keep)) return(NA_real_)
  sum(p[keep] * n[keep]) / sum(n[keep]) * 100
}
municipality_ids <- function(x, census) {
  k <- key(x)
  # Explicit spelling/order aliases only; Latte Heights is deliberately unresolved.
  aliases <- c(ordotchalanpago = 'chalanpagoordot', asanmaina = 'asan',
    mongmong = 'mongmongtotomaite', toto = 'mongmongtotomaite', maite = 'mongmongtotomaite',
    santaritasumai = 'santarita', hagat = 'agat', hagatna = 'hagatna', malesso = 'merizo',
    humatak = 'umatac', inalahan = 'inarajan', inalajan = 'inarajan', talofofo = 'talofofo')
  replace <- !is.na(k) & k %in% names(aliases)
  k[replace] <- unname(aliases[k[replace]])
  census$geoid[match(k, key(census$municipality))]
}

require_columns <- function(d, columns, context) {
  missing <- setdiff(columns, names(d))
  if (length(missing)) stop(context, ': missing columns: ', paste(missing, collapse = ', '))
}
issue_rows <- function(rows, issue, source = 'Schools', severity = 'Review') {
  if (!length(rows)) return(empty_issues())
  data.frame(source = source, row = as.integer(rows), severity = severity, issue = issue,
             stringsAsFactors = FALSE)[rep(seq_along(rows), length.out = length(rows)), , drop = FALSE]
}
empty_issues <- function() data.frame(source=character(),row=integer(),severity=character(),issue=character())

read_schools <- function(config, census, boundaries) {
  issues <- empty_issues()
  if (config$school_format == 'guam_workbook') {
    raw <- as.data.frame(readxl::read_excel(config$school_file, sheet=config$school_sheet, col_types='text'))
    names(raw) <- trimws(names(raw))
    require_columns(raw, c('SCHOOL','VILLAGE','LONGITUDE','LATITUDE','Total Number of Students Enrolled',
                          '2 MMR Doses','Only 1 MMR Dose','No MMR Doses','Have no Immunization Record'), 'School workbook')
    d <- data.frame(school_id = paste0('GU-SCH-', toupper(key(raw$SCHOOL))), school = clean_text(raw$SCHOOL),
      school_year = config$school_year, village_reported = clean_text(raw$VILLAGE),
      longitude=coordinates(raw$LONGITUDE), latitude=coordinates(raw$LATITUDE),
      enrollment=number(raw[['Total Number of Students Enrolled']]),
      mmr2=proportion(raw[['2 MMR Doses']]), mmr1=proportion(raw[['Only 1 MMR Dose']]),
      mmr0=proportion(raw[['No MMR Doses']]), no_record=proportion(raw[['Have no Immunization Record']]),
      medical_exemption=proportion(raw[['Has Medical Exemption']]),
      religious_exemption=proportion(raw[['Has Religious Exemption']]),
      source_row=seq_len(nrow(raw))+1L, source='Guam school assessment',
      cohort='All reported students; age/grade not supplied')
  } else if (config$school_format == 'standard_csv') {
    d <- read.csv(config$school_file, colClasses='character', na.strings='', check.names=FALSE)
    require_columns(d, c('school_id','school','school_year','village_reported','longitude','latitude',
                        'enrollment','mmr2','mmr1','mmr0','no_record','medical_exemption','religious_exemption','source','cohort'), 'Schools CSV')
    d$source_row <- seq_len(nrow(d))+1L
    for (v in c('longitude','latitude','enrollment')) d[[v]] <- number(d[[v]])
    for (v in c('mmr2','mmr1','mmr0','no_record','medical_exemption','religious_exemption')) {
      input <- number(d[[v]])
      if (any(input < 0 | input > 1, na.rm=TRUE)) stop('Schools CSV: ',v,' must be a proportion from 0 to 1; no implicit rescaling.')
      d[[v]] <- input
    }
  } else stop('Unsupported school_format')
  d <- d[!is.na(clean_text(d$school)), ]
  if (anyNA(clean_text(d$school_id)) || anyDuplicated(paste(d$school_id,d$school_year))) stop('School ID + school year must be present and unique.')
  invalid_n <- !is.na(d$enrollment) & (d$enrollment <= 0 | d$enrollment != floor(d$enrollment))
  issues <- bind_rows(issues, issue_rows(d$source_row[invalid_n], 'Invalid enrollment; excluded from coverage summaries'))
  d$enrollment[invalid_n] <- NA_real_
  d$geoid <- municipality_ids(d$village_reported,census)
  d$municipality <- census$municipality[match(d$geoid,census$geoid)]
  d$mapped <- is.finite(d$longitude) & is.finite(d$latitude) &
    d$longitude >= 144.55 & d$longitude <= 145.05 & d$latitude >= 13.15 & d$latitude <= 13.7
  d$coordinate_municipality <- NA_character_
  if (any(d$mapped)) {
    pts <- sf::st_as_sf(d[d$mapped,],coords=c('longitude','latitude'),crs=4326)
    intersections <- sf::st_intersects(pts,boundaries)
    gid <- vapply(intersections,function(i) if(length(i)==1L) boundaries$geoid[i] else NA_character_,character(1))
    d$coordinate_municipality[d$mapped] <- census$municipality[match(gid,census$geoid)]
  }
  mismatch <- d$mapped & (is.na(d$coordinate_municipality) | (!is.na(d$municipality) & d$coordinate_municipality != d$municipality))
  d$location_review <- mismatch | !d$mapped | is.na(d$geoid)
  issues <- bind_rows(issues,
    issue_rows(d$source_row[!d$mapped], 'Missing or out-of-Guam coordinates; school retained in tables'),
    issue_rows(d$source_row[mismatch], 'Reported village and supplied coordinates need reconciliation; neither is silently changed'),
    issue_rows(d$source_row[is.na(d$geoid)], 'Reported village does not match a Guam municipality'))
  d$reported <- is.finite(d$mmr2) & is.finite(d$enrollment) & d$enrollment>0
  issues <- bind_rows(issues,issue_rows(d$source_row[!d$reported], 'Enrollment or MMR2 coverage not reported',severity='Missing'))
  dose_sum <- rowSums(d[c('mmr2','mmr1','mmr0')],na.rm=TRUE)
  issues <- bind_rows(issues,issue_rows(d$source_row[dose_sum>1.002], 'Dose categories sum above 100%; review source'))
  d$coverage_pct <- 100*d$mmr2
  d$status <- ifelse(d$reported,'Reported','Not reported')
  list(data=d,issues=issues)
}

read_cases <- function(config,census) {
  issues <- empty_issues()
  if (config$case_format == 'guam_workbook') {
    r <- as.data.frame(readxl::read_excel(config$case_file,sheet=config$case_sheet,col_types='text'))
    names(r) <- gsub(' +',' ',trimws(gsub('[\r\n]',' ',names(r))))
    require_columns(r,c('Case ID','Disease','Case year','Area name','Area ID (if available)','Geographic area level'), 'Case workbook')
    d <- data.frame(case_id=clean_text(r[['Case ID']]),disease=clean_text(r$Disease),year=number(r[['Case year']]),
      area_name=clean_text(r[['Area name']]),geoid=clean_text(r[['Area ID (if available)']]),source_row=seq_len(nrow(r))+1L)
    shifted <- is.na(d$area_name) & !is.na(clean_text(r[['Geographic area level']]))
    d$area_name[shifted] <- clean_text(r[['Geographic area level']])[shifted]
    issues <- bind_rows(issues,issue_rows(d$source_row[shifted], 'Locality recovered from Geographic area level column',source='Cases'))
  } else if (config$case_format == 'standard_csv') {
    d <- read.csv(config$case_file,colClasses='character',na.strings='',check.names=FALSE)
    require_columns(d,c('case_id','disease','year','area_name','geoid'), 'Cases CSV')
    d$source_row <- seq_len(nrow(d))+1L
    d$case_id <- clean_text(d$case_id); d$area_name <- clean_text(d$area_name)
    d$disease <- clean_text(d$disease); d$year <- number(d$year); d$geoid <- clean_text(d$geoid)
  } else stop('Unsupported case_format')
  d <- d[!is.na(d$disease),]
  d$disease <- tools::toTitleCase(tolower(d$disease))
  bad_year <- !is.finite(d$year) | d$year != floor(d$year) | d$year<1900 | d$year>as.integer(substr(config$snapshot_date,1,4))
  issues <- bind_rows(issues,issue_rows(d$source_row[bad_year], 'Invalid or missing case year; retained as undated and excluded from year-filtered map',source='Cases'))
  d$year[bad_year] <- NA_real_
  duplicate <- !is.na(d$case_id) & duplicated(paste(d$disease,d$case_id))
  if (any(duplicate)) stop('Duplicate non-missing case IDs for a disease. Resolve before preparing data; source rows: ',paste(d$source_row[duplicate],collapse=', '))
  # Missing IDs such as N/A are not identifiers and must not collapse separate cases.
  issues <- bind_rows(issues,issue_rows(d$source_row[is.na(d$case_id)], 'No usable case ID; cross-extract deduplication cannot be verified',source='Cases'))
  name_id <- municipality_ids(d$area_name,census)
  invalid_id <- !is.na(d$geoid) & !d$geoid %in% census$geoid
  conflict <- !is.na(d$geoid) & !is.na(name_id) & d$geoid != name_id
  issues <- bind_rows(issues,issue_rows(d$source_row[invalid_id|conflict], 'Geography ID invalid or conflicts with locality; record left unmapped',source='Cases'))
  d$geoid[is.na(d$geoid)] <- name_id[is.na(d$geoid)]
  d$geoid[invalid_id|conflict] <- NA_character_
  d$municipality <- census$municipality[match(d$geoid,census$geoid)]
  d$area_name[is.na(d$area_name)] <- 'Unknown locality'
  issues <- bind_rows(issues,issue_rows(d$source_row[is.na(d$geoid)], 'Unresolved locality; included in reconciliation, not assigned to a municipality',source='Cases',severity='Missing'))
  # Only aggregated cases leave this function. DOB, dates, patient/case IDs and notes never enter app data.
  aggregate <- d %>% group_by(disease,year,geoid,municipality,area_name) %>% summarise(cases=n(),.groups='drop')
  aggregate$data_status <- config$case_status
  list(data=as.data.frame(aggregate),issues=issues,
       totals=data.frame(records=nrow(d),missing_ids=sum(is.na(d$case_id)),undated=sum(is.na(d$year))))
}

prepare_local <- function(config) {
  census <- read.csv(file.path(config$external_dir,'census_municipalities_2020.csv'),colClasses=c(geoid='character'),fileEncoding='UTF-8')
  boundaries <- sf::st_read(file.path(config$external_dir,'municipalities_2020.geojson'),quiet=TRUE)
  schools <- read_schools(config,census,boundaries)
  cases <- read_cases(config,census)
  issues <- bind_rows(schools$issues,cases$issues)
  dir.create(config$processed_dir,recursive=TRUE,showWarnings=FALSE)
  write.csv(schools$data,file.path(config$processed_dir,'schools.csv'),row.names=FALSE,na='',fileEncoding='UTF-8')
  write.csv(cases$data,file.path(config$processed_dir,'cases_aggregated.csv'),row.names=FALSE,na='',fileEncoding='UTF-8')
  write.csv(issues,file.path(config$processed_dir,'quality_issues.csv'),row.names=FALSE,na='',fileEncoding='UTF-8')
  bundle <- list(schools=schools$data,cases=cases$data,case_totals=cases$totals,issues=issues,
    census=census,boundaries=boundaries,config=config,
    source_hashes=tools::md5sum(c(config$school_file,config$case_file)))
  saveRDS(bundle,file.path(config$processed_dir,'dashboard.rds'))
  message(nrow(schools$data),' schools; ',sum(schools$data$reported),' reporting. ',sum(cases$data$cases),' case records; ',sum(cases$data$cases[is.na(cases$data$geoid)]),' unmapped.')
  invisible(bundle)
}
