source('R/library.R')
invisible(dashboard_use_library())
if (.Platform$OS.type == 'windows') invisible(Sys.setlocale('LC_CTYPE', 'English_United States.utf8'))
cache_dir <- file.path(tempdir(),'guam-preparedness-cache')
dir.create(cache_dir,recursive=TRUE,showWarnings=FALSE)
Sys.setenv(R_USER_CACHE_DIR=normalizePath(cache_dir))
source('R/dependencies.R')
required <- dashboard_packages()
missing <- required[!vapply(required, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) {
  if (Sys.getenv('R_CONFIG_ACTIVE') %in% c('connect_cloud', 'rsconnect')) {
    stop('Deployment dependencies are missing: ',paste(missing,collapse=', '),
      '. Regenerate manifest.json with scripts/write_manifest.R and redeploy.',call.=FALSE)
  }
  stop('Install packages first: source("scripts/install_packages.R"). Missing: ', paste(missing, collapse = ', '))
}
suppressPackageStartupMessages(library(dplyr))
options(stringsAsFactors = FALSE)
