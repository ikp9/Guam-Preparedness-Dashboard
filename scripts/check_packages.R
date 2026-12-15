# Called by the installer in a disposable R process. Package DLLs are released
# when this process exits, before the parent attempts any installation.
source('R/dependencies.R')
source('R/library.R')
invisible(dashboard_use_library())
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L) stop('Expected an output CSV path.')
installed <- installed.packages(noCache = TRUE)
dependencies <- tools::package_dependencies(dashboard_packages(), db = installed,
  which = c('Depends', 'Imports', 'LinkingTo'), recursive = TRUE)
packages <- setdiff(unique(c(dashboard_packages(), unlist(dependencies, use.names = FALSE))), 'R')
results <- lapply(packages, function(package) {
  problem <- tryCatch({
    suppressWarnings(loadNamespace(package))
    ''
  }, error = function(e) conditionMessage(e))
  data.frame(package = package, available = identical(problem, ''),
             detail = problem, stringsAsFactors = FALSE)
})
write.csv(do.call(rbind, results), args[[1]], row.names = FALSE)
