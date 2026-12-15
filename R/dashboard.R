metric_labels <- c(large_households_pct='Households with 5+ people (%)',
  no_vehicle_pct='Households without a vehicle (%)', poverty_pct='People below poverty level (%)',
  children_households_pct='Under 18 among people in households (%)',
  density='Residents per land km2',population='Resident population')
metric_notes <- c(
  large_households_pct='2020 Census HBG1. Households with 5 or more people / all occupied housing units. Context for outreach planning; not an estimate of under-vaccination.',
  no_vehicle_pct='2020 Census HBG26. Owner + renter households with no vehicle / occupied housing units excluding military housing. A potential access barrier, not travel time.',
  poverty_pct='2020 Census PBG73. People below the 2019 poverty level / people in households with poverty status determined, excluding military housing. Group quarters are outside this universe.',
  children_households_pct='2020 Census PCT2. People under 18 in households / all people in households. Excludes group quarters; not school enrollment or vaccination eligibility.',
  density='2020 Census P1 population / Census land area (km2). Residential density, not contact or transmission intensity.',
  population='2020 Census P1: total resident population. These counts describe 2020, not the current population.')
fmt_n <- function(x) ifelse(is.na(x),'Not reported',format(round(x),big.mark=',',trim=TRUE,scientific=FALSE))
fmt_pct <- function(x) ifelse(is.na(x),'Not reported',sprintf('%.1f%%',x))
esc <- function(x) as.character(htmltools::htmlEscape(ifelse(is.na(x),'Not reported',as.character(x))))

mmr2_reference <- 95

school_band <- function(s) {
  ifelse(!s$reported | is.na(s$coverage_pct),'Not reported',
    ifelse(s$coverage_pct<90,'Below 90%',ifelse(s$coverage_pct<95,'90% to <95%','95% to 100%')))
}
school_colors <- c('Below 90%'='#c94838','90% to <95%'='#f2cf3a',
                   '95% to 100%'='#2e8b57','Not reported'='#8a96a3')

case_summary <- function(cases, disease, years, geoid='All') {
  x <- cases[cases$disease == disease & !is.na(cases$year) & cases$year>=years[1] & cases$year<=years[2],,drop=FALSE]
  if (!identical(geoid,'All')) x <- x[!is.na(x$geoid) & x$geoid==geoid,,drop=FALSE]
  x
}
municipality_summary <- function(s,census,cases) {
  result <- s %>% group_by(geoid) %>% summarise(schools=n(),reporting=sum(reported),
    enrollment_reported=sum(enrollment[reported]),below_reference=sum(reported & mmr2*100 < mmr2_reference,na.rm=TRUE),
    coverage_pct=weighted_coverage(mmr2,enrollment),.groups='drop')
  history <- cases %>% filter(!is.na(geoid)) %>% group_by(geoid) %>% summarise(historical_records=sum(cases),.groups='drop')
  left_join(left_join(census,result,by='geoid'),history,by='geoid')
}

new_preparedness_map <- function() {
  leaflet::leaflet(options=leaflet::leafletOptions(minZoom=8,maxZoom=18,
    preferCanvas=FALSE,zoomAnimation=FALSE,fadeAnimation=FALSE,markerZoomAnimation=FALSE)) %>%
    leaflet::addMapPane('census',zIndex=410) %>%
    leaflet::addMapPane('population',zIndex=420) %>%
    leaflet::addMapPane('cases',zIndex=430) %>%
    leaflet::addMapPane('schools',zIndex=440)
}

case_icons <- function(counts) {
  size <- 20+sqrt(counts)*6
  svg <- sprintf(paste0('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">',
    '<polygon points="50,3 97,50 50,97 3,50" fill="#79549f" fill-opacity="0.92" stroke="#ffffff" stroke-width="5"/>',
    '<text x="50" y="51" text-anchor="middle" dominant-baseline="middle" ',
    'font-family="Arial,sans-serif" font-size="34" font-weight="bold" fill="#ffffff">%s</text></svg>'),counts)
  urls <- vapply(svg,function(x) paste0('data:image/svg+xml;base64,',jsonlite::base64_enc(charToRaw(x))),character(1))
  leaflet::icons(iconUrl=urls,iconWidth=size,iconHeight=size,iconAnchorX=size/2,iconAnchorY=size/2)
}

make_map <- function(bundle,schools,cases,metric='large_households_pct',layers=c('census','schools','cases'),
                     geoid='All',tiles=TRUE,grid=NULL,map=NULL) {
  census <- bundle$census
  areas <- left_join(bundle$boundaries,census,by='geoid')
  domain <- census[[metric]]
  pal <- leaflet::colorNumeric(c('#edf4f1','#91c8b8','#3b947f','#195849'),domain=domain,na.color='#dbe1e7')
  areas$label <- paste0('<b>',esc(areas$municipality),'</b><br>',esc(metric_labels[[metric]]),': ',
    ifelse(is.na(areas[[metric]]),'Unavailable',format(round(areas[[metric]],1),big.mark=',',trim=TRUE)),
    '<br>2020 residents: ',fmt_n(areas$population))
  m <- if (is.null(map)) new_preparedness_map() else map
  if (tiles) m <- leaflet::addTiles(m,urlTemplate='https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors')
  if ('census' %in% layers) {
    m <- leaflet::addPolygons(m,data=areas,layerId=~geoid,fillColor=pal(areas[[metric]]),
      fillOpacity=.62,color='#617f7a',weight=1,opacity=.8,popup=~label,
      options=leaflet::pathOptions(pane='census'),
      highlightOptions=leaflet::highlightOptions(weight=3,color='#163c4b'),group='Census context')
    m <- leaflet::addLegend(m,'bottomleft',pal=pal,values=domain,layerId='census-legend',
      title=paste0('Census 2020<br>',esc(metric_labels[[metric]])),opacity=.8)
  }
  if ('grid' %in% layers && !is.null(grid)) {
    gp <- leaflet::colorNumeric(c('#fff0b5','#f1a33b','#a73c0c'),domain=c(1,80),na.color='transparent')
    m <- leaflet::addRasterImage(m,grid,colors=gp,opacity=.85,group='SPC modeled population',
      maxBytes=8*1024*1024,method='ngb',options=leaflet::gridOptions(pane='population'))
    m <- leaflet::addLegend(m,'bottomright',pal=gp,values=c(1,80),layerId='grid-legend',
      title='SPC estimated residents<br>per ~100 m cell (2020)',opacity=.85)
  }
  if ('cases' %in% layers && nrow(cases)) {
    disease_label <- paste(unique(cases$disease),collapse=', ')
    totals <- cases %>% filter(!is.na(geoid)) %>% group_by(geoid) %>% summarise(cases=sum(cases),.groups='drop')
    if (nrow(totals)) {
      pts <- suppressWarnings(sf::st_point_on_surface(sf::st_transform(areas,32655))) %>% sf::st_transform(4326)
      pts <- inner_join(pts,totals,by='geoid')
      m <- leaflet::addMarkers(m,data=pts,layerId=~paste0('cases-',geoid),icon=case_icons(pts$cases),
        options=leaflet::markerOptions(pane='cases'),
        popup=~paste0('<b>',esc(municipality),'</b><br>',cases,' historical ',esc(disease_label),
                     ' records<br>Municipality symbol, not a case location.<br>Incomplete extract; no incidence rate.'),
        label=~paste0(municipality,': ',cases,' historical records'),group='Historical cases')
      m <- leaflet::addControl(m,html=paste0('<div style="font-size:11px"><b>Historical cases</b><br>',
        '<span style="color:#79549f;font-size:20px;vertical-align:middle">&#9670;</span> ',
        'Number = records in municipality</div>'),position='bottomright',layerId='case-legend')
    }
  }
  if ('schools' %in% layers) {
    s <- schools[schools$mapped,,drop=FALSE]
    if (nrow(s)) {
      s$color <- unname(school_colors[school_band(s)])
      s$popup <- paste0('<b>',esc(s$school),'</b><br>School year ',esc(s$school_year),
        '<br>Reported village: ',esc(s$village_reported),'<br>Enrollment: ',fmt_n(s$enrollment),
        '<br>2 MMR doses: ',fmt_pct(s$coverage_pct),'<br>No immunization record: ',fmt_pct(s$no_record*100),
        '<br><small>All reported students; age/grade mix unknown.',
        ifelse(s$location_review,' Supplied location needs review.',''),'</small>')
      m <- leaflet::addCircleMarkers(m,data=s,lng=~longitude,lat=~latitude,layerId=~school_id,
        options=leaflet::pathOptions(pane='schools'),
        radius=6,color=ifelse(s$location_review,'#793f34','#ffffff'),weight=ifelse(s$location_review,2.5,1.3),fillColor=~color,fillOpacity=.96,popup=~popup,
        label=~paste0(school,': ',fmt_pct(coverage_pct)),group='School coverage')
    }
    m <- leaflet::addLegend(m,'topright',colors=unname(school_colors),labels=names(school_colors),
      title='School MMR: 2 doses (circles)',opacity=1,layerId='school-legend')
  }
  m <- leaflet::addScaleBar(m,'bottomleft')
  m <- leaflet::addControl(m,html=paste0('<div style="font-size:11px;max-width:270px"><b>Guam preparedness | working data</b><br>',
    'Schools ',esc(paste(unique(schools$school_year),collapse=', ')),
    ' · Census 2020<br>Historical case extract incomplete. Blank areas are not verified zeros.</div>'),position='topleft')
  if (geoid!='All') {
    b <- sf::st_bbox(areas[areas$geoid==geoid,])
    m <- leaflet::fitBounds(m,b[['xmin']],b[['ymin']],b[['xmax']],b[['ymax']])
  } else m <- leaflet::fitBounds(m,144.60,13.23,144.97,13.67)
  m
}

export_bundle <- function(path,bundle,schools,cases,metric,layers,geoid,years,disease,tiles,grid,notes='') {
  path <- file.path(normalizePath(dirname(path),mustWork=TRUE),basename(path))
  td <- tempfile('guam-export-'); dir.create(td)
  on.exit(unlink(td,recursive=TRUE),add=TRUE)
  school_export <- schools %>% select(school_id,coverage_pct,school,school_year,municipality,enrollment,
    mmr1,mmr0,no_record,medical_exemption,religious_exemption,longitude,latitude,status,location_review,source,cohort)
  write.csv(school_export,file.path(td,'school_coverage.csv'),row.names=FALSE,na='')
  totals <- cases %>% filter(!is.na(geoid)) %>% group_by(geoid) %>% summarise(value=sum(cases),.groups='drop')
  history <- left_join(bundle$census[c('geoid','municipality')],totals,by='geoid')
  if(geoid!='All') history <- history[history$geoid==geoid,]
  history <- history[c('geoid','value','municipality')]
  history$disease <- disease; history$start_year<-years[1]; history$end_year<-years[2]
  history$data_status <- ifelse(is.na(history$value),'No records in incomplete extract; not a verified zero','Incomplete extract')
  write.csv(history,file.path(td,'historical_cases.csv'),row.names=FALSE,na='')
  write.csv(cases[is.na(cases$geoid),],file.path(td,'unmapped_cases.csv'),row.names=FALSE,na='')
  context <- bundle$census
  if(geoid!='All') context<-context[context$geoid==geoid,]
  context <- data.frame(geoid=context$geoid,value=context[[metric]],municipality=context$municipality)
  write.csv(context,file.path(td,'census_context.csv'),row.names=FALSE,na='')
  map <- make_map(bundle,schools,cases,metric,layers,geoid,tiles,grid)
  htmlwidgets::saveWidget(map,file.path(td,'preparedness_map.html'),selfcontained=FALSE,libdir='map_files',title='Guam VPD preparedness')
  metadata <- c('Guam VPD preparedness - local analytical export',paste('Source snapshot:',bundle$config$snapshot_date),
    paste('School year:',paste(unique(schools$school_year),collapse=', ')),
    paste('Reporting-school weighted MMR2 (%):',round(weighted_coverage(schools$mmr2,schools$enrollment),4)),
    paste('Disease / years:',disease,paste(years,collapse='-')),paste('Municipality filter:',geoid),paste('Fixed MMR2 reference:',mmr2_reference,'%'),
    paste('Visible layers:',paste(layers,collapse=', ')),paste('Census metric:',metric),metric_notes[[metric]],
    'MMR2 colors: below 90% red; 90% to below 95% yellow; 95% to 100% green; not reported gray. Color thresholds are fixed.',
    'School coverage = reported proportion. Weighted summary = sum(proportion * enrollment) / sum(enrollment), reporting schools only.',
    'Source percentages are rounded. Do not interpret estimated numerator products as exact vaccinated counts.',
    'Dash/blank values are missing, not zero. School sites are not student residences or attendance areas.',
    'Historical cases are incomplete. Missing municipality values are not zero. No case-level records are exported.',
    'The line list alone is used; the overlapping aggregate sheet is not added. Locality basis and case classification require confirmation.',
    'Census and SPC data describe different populations and vintages; the SPC grid is modeled, not a Census 2020 enumeration.',
    'SPC grid: Pacific Community Statistics for Development Division, CC BY; https://pacificdata.org/data/dataset/gum_population_grid_2020',
    'Census: https://www.census.gov/data/tables/2020/dec/2020-guam.html',
    'Unzip the entire archive before opening preparedness_map.html. Basemap tiles need internet if enabled.',
    paste('Analyst notes:',notes))
  writeLines(metadata,file.path(td,'README.txt'),useBytes=TRUE)
  zip::zipr(path,files=list.files(td,full.names=TRUE),root=td)
}
