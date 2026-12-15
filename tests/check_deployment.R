# Validate the manifest and run the packaged app without the source workbooks.
local({
  source('R/bootstrap.R')
  root <- normalizePath('.',winslash='/')
  manifest <- jsonlite::read_json('manifest.json',simplifyVector=FALSE)
  stopifnot(identical(manifest$metadata$appmode,'shiny'),
    all(dashboard_packages() %in% names(manifest$packages)))
  files <- names(manifest$files)
  stopifnot(all(file.exists(files)),
    !any(grepl('(^|/)([.]Rlibrary|tmp|output|raw)(/|$)|[.](xlsx|msg|pdf|dll)$',files)))
  checksums <- vapply(manifest$files,function(x) x$checksum,character(1))
  stopifnot(identical(unname(checksums),unname(tools::md5sum(files))))
  stopifnot(all(vapply(manifest$packages,function(x)
    identical(x$Source,'CRAN') && identical(x$Repository,'https://cloud.r-project.org'),logical(1))))
  cat('PASS: manifest file checksums, runtime dependencies and package sources are complete\n')

  archive <- file.path(root,'output','guam-connect-cloud.zip')
  contents <- unzip(archive,list=TRUE)$Name
  contents <- contents[!grepl('/$',contents)]
  stopifnot(setequal(contents,c(files,'manifest.json')))
  stage <- tempfile('guam-connect-cloud-')
  dir.create(stage)
  stage <- normalizePath(stage,winslash='/')
  stopifnot(startsWith(stage,paste0(normalizePath(tempdir(),winslash='/'),'/')))
  old_libraries <- .libPaths()
  old_profile <- Sys.getenv('R_CONFIG_ACTIVE',unset=NA_character_)
  on.exit({
    setwd(root)
    .libPaths(old_libraries)
    if (is.na(old_profile)) Sys.unsetenv('R_CONFIG_ACTIVE') else Sys.setenv(R_CONFIG_ACTIVE=old_profile)
    unlink(stage,recursive=TRUE)
  },add=TRUE)
  unzip(archive,exdir=stage)
  setwd(stage)

  # Simulate the service-provided library, which must remain first at startup.
  host_library <- file.path(stage,'host-library')
  dir.create(host_library)
  .libPaths(c(host_library,old_libraries))
  expected_libraries <- .libPaths()
  Sys.setenv(R_CONFIG_ACTIVE='connect_cloud')
  app <- source('app.R',local=TRUE)$value
  stopifnot(inherits(app,'shiny.appobj'),identical(.libPaths(),expected_libraries),
    !file.exists(config$school_file),!file.exists(config$case_file),
    nrow(bundle$schools)==65,sum(bundle$cases$cases)==31,!stale,
    !is.null(population_grid),!dir.exists('tmp'),!isTRUE(app$options$launch.browser))
  cat('PASS: packaged app starts from prepared data and preserves the hosting library\n')

  shiny::testServer(server,{
    session$setInputs(section='Preparedness map',school_year='2025-26',municipality='All',
      metric='large_households_pct',disease='Measles',years=c(2000,2026),
      layers=c('census','schools','cases','grid'),tiles=FALSE,notes='Deployment check')
    stopifnot(nrow(schools())==65,sum(cases()$cases)==16)
    invisible(output$kpis);invisible(output$map);invisible(output$planning)
    invisible(output$source_table)
  })
  cat('PASS: packaged Shiny server renders map, counts, municipality summaries and sources\n')
})
