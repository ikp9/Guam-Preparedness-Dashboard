# Binary packages must not be shared between R minor versions or platforms.
# This helper uses base R only, so setup can call it before loading packages.
dashboard_library <- function() {
  series <- paste(R.version$major, strsplit(R.version$minor, '.', fixed = TRUE)[[1]][1], sep = '.')
  file.path('.Rlibrary', paste0('R-', series), R.version$platform)
}

dashboard_use_library <- function(create = FALSE) {
  path <- dashboard_library()
  if (create) dir.create(path, recursive = TRUE, showWarnings = FALSE)
  if (create && !dir.exists(path)) stop('Cannot create package library: ', path, call. = FALSE)
  # Exclude the former mixed-version project library and user/site libraries.
  # Setup and the app must resolve the same packages, including in --vanilla R.
  .libPaths(c(if (dir.exists(path)) normalizePath(path, winslash = '/'), .Library),
            include.site = FALSE)
  normalizePath(path, winslash = '/', mustWork = FALSE)
}
