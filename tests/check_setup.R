# Run with Rscript --vanilla tests/check_setup.R after installing dependencies.
# Simulated repairs below never download or replace installed packages.
local({
  source('R/library.R', local = TRUE)
  legacy <- normalizePath('.Rlibrary', winslash = '/')
  .libPaths(c(legacy, .libPaths()))
  active <- dashboard_use_library(create = TRUE)
  stopifnot(identical(.libPaths()[1], active), !legacy %in% .libPaths(),
    identical(.libPaths()[-1], normalizePath(.Library, winslash = '/')))
  cat('PASS: the app excludes the legacy mixed-version and user/site libraries\n')

  before <- loadedNamespaces()
  source('scripts/install_packages.R', local = TRUE)
  stopifnot(identical(sort(before), sort(loadedNamespaces())))
  cat('PASS: package checks leave package DLLs unloaded in the caller\n')

  fixture <- new.env(parent = globalenv())
  fixture$probes <- 0L
  fixture$installs <- 0L
  fixture$tempfile <- function(pattern, fileext) {
    fixture$report <- base::tempfile(pattern, fileext = fileext)
    fixture$report
  }
  fixture$system2 <- function(...) {
    fixture$probes <- fixture$probes + 1L
    available <- fixture$probes > 1L
    write.csv(data.frame(package = 'digest', available = available,
      detail = if (available) '' else 'Simulated dependency load failure'),
      fixture$report, row.names = FALSE)
    character()
  }
  fixture$install.packages <- function(pkgs, ...) {
    stopifnot(identical(pkgs, 'digest'))
    fixture$installs <- fixture$installs + 1L
  }
  source('scripts/install_packages.R', local = fixture)
  stopifnot(fixture$probes == 2L, fixture$installs == 1L)
  cat('PASS: setup repairs a failing dependency and rechecks without querying base metadata\n')
})
