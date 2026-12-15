# Run locally from the project root. Generates files only; does not publish.
local({
  source('R/bootstrap.R')
  source('config.R')
  source('R/prepare_data.R')
  if (!requireNamespace('rsconnect',quietly=TRUE)) {
    stop('Install the publishing helper first: install.packages("rsconnect", lib=dashboard_library()), then rerun this script.',call.=FALSE)
  }

  # Ship the prepared aggregate bundle so the server never needs raw workbooks.
  if (all(file.exists(c(config$school_file,config$case_file)))) prepare_local(config)
  app_files <- c(
    'app.R','config.R','DEPLOYMENT.md',
    'R/bootstrap.R','R/library.R','R/dependencies.R','R/prepare_data.R','R/dashboard.R',
    'www/styles.css','data/source_register.csv','data/processed/dashboard.rds',
    'data/external/census_municipalities_2020.csv','data/external/census_variables.csv',
    'data/external/municipalities_2020.geojson','data/external/cache_manifest.csv',
    'data/external/public_source_manifest.csv','data/external/spc_population_README.txt'
  )
  grid_file <- file.path(config$external_dir,'spc_population_2020.tif')
  if (file.exists(grid_file)) app_files <- c(app_files,grid_file)
  absent <- app_files[!file.exists(app_files)]
  if (length(absent)) stop('Missing deployment files: ',paste(absent,collapse=', '),call.=FALSE)

  previous_options <- options(repos=c(CRAN='https://cloud.r-project.org'))
  on.exit(options(previous_options),add=TRUE)
  rsconnect::writeManifest(appDir='.',appFiles=app_files,appPrimaryDoc='app.R',
    appMode='shiny',quarto=FALSE)

  manifest <- jsonlite::read_json('manifest.json',simplifyVector=FALSE)
  absent_packages <- setdiff(dashboard_packages(),names(manifest$packages))
  if (length(absent_packages)) stop('Manifest is missing required packages: ',paste(absent_packages,collapse=', '))
  absent_files <- setdiff(app_files,names(manifest$files))
  if (length(absent_files)) stop('Manifest is missing app files: ',paste(absent_files,collapse=', '))

  dir.create('output',showWarnings=FALSE)
  archive <- file.path(normalizePath('output',winslash='/'),'guam-connect-cloud.zip')
  zip::zipr(archive,files=c(app_files,'manifest.json'),root=normalizePath('.',winslash='/'),mode='mirror')
  archive_files <- unzip(archive,list=TRUE)$Name
  stopifnot(setequal(archive_files,c(app_files,'manifest.json')))
  message('Created manifest.json for R ',manifest$platform,' with ',length(manifest$packages),' packages.')
  message('Created ',archive,' with the app and prepared data. Nothing has been published.')
})
