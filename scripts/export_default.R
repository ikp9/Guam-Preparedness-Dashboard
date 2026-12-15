source('R/bootstrap.R')
source('config.R')
source('R/prepare_data.R')
source('R/dashboard.R')
b <- readRDS(file.path(config$processed_dir,'dashboard.rds'))
dir.create('output',showWarnings=FALSE)
school_year <- tail(sort(unique(b$schools$school_year)),1)
s <- b$schools[b$schools$school_year==school_year,]
years <- c(2000,as.integer(substr(b$config$snapshot_date,1,4)))
c <- case_summary(b$cases,'Measles',years)
export_bundle('output/guam-preparedness-measles.zip',b,s,c,'large_households_pct',
  c('census','schools','cases'),'All',years,'Measles',FALSE,NULL,
  'Initial review package. Offline basemap; municipality boundaries remain available. Local validation pending.')
cat('Created output/guam-preparedness-measles.zip\n')
