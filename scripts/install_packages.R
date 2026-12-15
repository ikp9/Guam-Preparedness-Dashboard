# Run from the project root, before loading the app. Checks run in another R
# process so checking a package does not itself lock a DLL we may need to replace.
local({
  if (!file.exists('scripts/check_packages.R')) stop('Run setup from the dashboard project directory.', call. = FALSE)
  source('R/library.R', local = TRUE)
  project_library <- dashboard_use_library(create = TRUE)
  message('Using R ', getRversion(), ' with package library:\n  ', project_library)
  rscript <- file.path(R.home('bin'), if (.Platform$OS.type == 'windows') 'Rscript.exe' else 'Rscript')

  check_packages <- function() {
    report <- tempfile('guam-package-check-', fileext = '.csv')
    on.exit(unlink(report), add = TRUE)
    log <- suppressWarnings(system2(rscript,
      c('--vanilla', shQuote(normalizePath('scripts/check_packages.R')), shQuote(report)),
      stdout = TRUE, stderr = TRUE))
    status <- attr(log, 'status')
    if ((!is.null(status) && status != 0L) || !file.exists(report)) {
      stop('Could not check packages in a fresh R process:\n', paste(log, collapse = '\n'), call. = FALSE)
    }
    read.csv(report, stringsAsFactors = FALSE, na.strings = character())
  }

  result <- check_packages()
  missing <- result$package[!result$available]
  if (!length(missing)) {
    message('All ', nrow(result), ' dashboard packages and dependencies load in a fresh R process. No installation needed.')
  } else {
    message('Packages needing installation or repair:\n', paste(
      paste0('  ', result$package[!result$available], ': ', result$detail[!result$available]), collapse = '\n'))

    # A failed load can leave dependencies loaded. Do not try to unload them or
    # replace their DLLs inside the user's active R session.
    # The base namespace has no package-path metadata and rejects this query.
    local_loaded <- vapply(setdiff(loadedNamespaces(), 'base'), function(package) {
      path <- getNamespaceInfo(asNamespace(package), 'path')
      startsWith(tolower(normalizePath(path, winslash = '/', mustWork = FALSE)),
                 paste0(tolower(project_library), '/'))
    }, logical(1))
    if (.Platform$OS.type == 'windows' && any(local_loaded)) {
      stop('Restart RStudio\'s R session (Session > Restart R), stop any running dashboard, ',
           'then source("scripts/install_packages.R") before loading packages. ',
           'This session has packages from .Rlibrary loaded: ',
           paste(names(local_loaded)[local_loaded], collapse = ', '), call. = FALSE)
    }
    locks <- list.files(project_library, pattern = '^00LOCK', full.names = TRUE)
    if (length(locks)) {
      stop('An installation lock remains: ', paste(locks, collapse = ', '),
           '. First stop other installations and R sessions using this library. ',
           'Remove only a confirmed stale 00LOCK directory, then rerun setup.', call. = FALSE)
    }
    install.packages(missing, repos = 'https://cloud.r-project.org', lib = project_library,
      type = if (.Platform$OS.type == 'windows') 'binary' else .Platform$pkgType)
    result <- check_packages()
    if (any(!result$available)) {
      stop('These packages still cannot load:\n', paste(
        paste0('  ', result$package[!result$available], ': ', result$detail[!result$available]), collapse = '\n'),
        '\nOn Windows, stop the dashboard and restart other R sessions using .Rlibrary before retrying. ',
        'A permission-denied DLL message can mean another R process still holds the file.', call. = FALSE)
    }
    message('All ', nrow(result), ' dashboard packages and dependencies load in a fresh R process.')
  }
})
