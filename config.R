# Source files can be replaced here when Guam supplies an updated extract.
config <- list(
  school_file = 'data/School Geocodes and SY25-26 MMR Assessment.xlsx',
  school_sheet = 'school_test',
  school_year = '2025-26',
  school_format = 'guam_workbook', # or 'standard_csv'; see data/templates/
  case_file = 'data/Guam_VPD_Mapping_Data_12.09.2026.xlsx',
  case_format = 'guam_workbook', # or 'standard_csv' (one case per row)
  case_sheet = '1 VPD Linelist',
  case_status = 'Incomplete historical extract; case classification and location basis unconfirmed',
  snapshot_date = '2026-12-14',
  external_dir = 'data/external',
  processed_dir = 'data/processed'
)
