# Direct dependencies used by the app and its data preparation/export scripts.
# Keep this file free of package-loading calls: setup sources it before installing.
dashboard_packages <- function() c(
  'shiny', 'bslib', 'leaflet', 'sf', 'readxl', 'dplyr', 'ggplot2', 'DT',
  'jsonlite', 'htmlwidgets', 'htmltools', 'zip', 'raster', 'terra'
)
