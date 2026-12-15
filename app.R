source('R/bootstrap.R')
source('config.R')
source('R/prepare_data.R')
source('R/dashboard.R')
library(shiny)
library(bslib)
bundle_path <- file.path(config$processed_dir,'dashboard.rds')
if (!file.exists(bundle_path)) {
  if (!file.exists(file.path(config$external_dir,'census_municipalities_2020.csv')))
    stop('Run source("scripts/fetch_external_data.R") first, then source("scripts/prepare_data.R").')
  prepare_local(config)
}
bundle <- readRDS(bundle_path)
grid_path <- file.path(config$external_dir,'spc_population_2020.tif')
population_grid <- if(file.exists(grid_path)) raster::raster(grid_path) else NULL
years <- range(c(2000,as.integer(substr(bundle$config$snapshot_date,1,4)),bundle$cases$year),na.rm=TRUE)
current_hashes <- if(all(file.exists(names(bundle$source_hashes)))) tools::md5sum(names(bundle$source_hashes)) else NULL
import_keys <- c('school_file','school_sheet','school_year','school_format','case_file','case_format','case_sheet','case_status','snapshot_date')
stale <- (!is.null(current_hashes) && !identical(unname(current_hashes),unname(bundle$source_hashes))) ||
  !identical(config[import_keys],bundle$config[import_keys])

help_block <- function(title,...) tags$div(class='help-block',tags$h4(title),...)
kpi <- function(title,value,detail) tags$div(class='kpi',tags$div(class='kpi-title',title),
  tags$div(class='kpi-value',value),tags$div(class='kpi-detail',detail))

ui <- page_sidebar(
  title=tags$div(class='brand',tags$span(class='brand-mark','GU'),
    tags$div(tags$strong('Guam preparedness'),tags$small('VACCINE-PREVENTABLE DISEASES')),
    tags$span(class='draft-badge','WORKING DATA')),
  theme=bs_theme(version=5,bootswatch=NULL,primary='#147d85',secondary='#607d8b',
    bg='#f3f6f8',fg='#173348',base_font='system-ui',heading_font='system-ui'),
  fillable=FALSE,
  sidebar=sidebar(width=280,open='desktop',
    tags$div(class='sidebar-heading','Explore the evidence'),
    selectInput('school_year','School year',choices=sort(unique(bundle$schools$school_year)),selected=tail(sort(unique(bundle$schools$school_year)),1),selectize=FALSE),
    selectInput('municipality','Municipality',choices=c('All Guam'='All',setNames(bundle$census$geoid,bundle$census$municipality)),selectize=FALSE),
    selectInput('metric','Census context',choices=setNames(names(metric_labels),unname(metric_labels)),selectize=FALSE),
    tags$hr(),
    selectInput('disease','Historical disease',choices=sort(unique(bundle$cases$disease)),selected='Measles',selectize=FALSE),
    sliderInput('years','Historical record years',min=years[1],max=years[2],value=years,step=1,sep=''),
    checkboxGroupInput('layers','Map layers',choices=c('School coverage (circles)'='schools','Historical cases (diamonds)'='cases',
      if(!is.null(population_grid)) c('SPC population estimates (100 m grid)'='grid'),
      'Census context (municipalities)'='census'),selected=c('census','schools','cases')),
    if(!is.null(population_grid)) tags$p(class='sidebar-note',
      'SPC: orange cells show estimated residents per roughly 100 m cell in 2020. Darker orange means more people. Toggle each layer independently.'),
    checkboxInput('tiles','Use online street basemap',TRUE),
    tags$hr(),downloadButton('export','Download map + data',class='btn-primary'),
    tags$p(class='sidebar-note','ZIP includes an HTML map, CSV layers, and methods for the current selection.'),
    tags$div(class='sidebar-foot','LOCAL PLANNING WORKSPACE',tags$br(),paste('Source snapshot',bundle$config$snapshot_date))),
  tags$head(tags$link(rel='stylesheet',type='text/css',href='styles.css')),
  tags$div(class='intro',tags$div(tags$span(class='eyebrow','IMMUNIZATION / GUAM'),
    tags$h1('See the gaps. Plan the next step.'),tags$p('Explore school vaccination coverage alongside historical VPD records and community context.'))),
  if(stale) tags$div(class='notice','The inputs or import configuration have changed since this dashboard was prepared. Run scripts/prepare_data.R to refresh.'),
  tags$div(class='notice',tags$strong('Incomplete inputs. '),
    'School nonresponse and unresolved case locations remain visible. Historical records are not a complete surveillance series.'),
  uiOutput('kpis'),
  navset_card_tab(id='section',
    nav_panel('Preparedness map',
      layout_columns(col_widths=c(9,3),
        card(class='map-card',card_header(tags$div(tags$strong('Coverage in context'),tags$span(class='card-subtitle','School points · municipal context'))),
          leaflet::leafletOutput('map',height='590px'),card_footer(uiOutput('map_caption'))),
        tags$div(class='map-aside',
          card(card_header('Read the layers together'),
            tags$p('Start with low school coverage or missing assessments. Use household and access context to plan outreach.'),
            tags$p('Purple diamonds show historical record counts by municipality; circles show school coverage. Case symbols do not mark homes or transmission sites.'),
            tags$p('Census shading sits below the SPC population grid. Orange grid cells are modeled population estimates based on older census counts and settlement locations.'),
            tags$p('Click a school or municipality to inspect its values.')),
          card(card_header('Selection details'),uiOutput('selection_detail')),
          card(card_header('Planning notes'),textAreaInput('notes',NULL,placeholder='Record follow-up questions or outreach considerations for the export.',rows=5)),
          card(class='quiet-card',tags$strong('No composite risk score'),tags$p('These layers support local review. They do not establish individual vaccination status or predict an outbreak.')))),
      card(card_header('Municipality review table'),tags$p(class='table-note','School summaries use the reported school village, not student residence. Historical blanks mean no records in this incomplete extract.'),DT::DTOutput('planning'))),
    nav_panel('School coverage',
      layout_columns(col_widths=c(8,4),
        card(card_header('Two-dose MMR coverage by school'),plotOutput('coverage_plot',height='520px')),
        card(card_header('How to read coverage'),tags$p('Each row is a school site. Proportions in the source workbook are already percentages stored as fractions.'),
          tags$p('Counts of schools below 95% and the dashed chart line use a fixed 95% MMR2 reference.'),
          tags$p('The overall estimate is weighted by enrollment among reporting schools. Missing schools contribute to neither numerator nor denominator.'),
          tags$p('A school without records is different from a school reporting zero doses. Exemptions may overlap dose or record categories and are never added to estimate susceptibility.'),
          tags$p('The source mixes ages and grades, including early childhood settings. Two-dose coverage alone cannot determine whether younger children are up to date.'),
          uiOutput('school_reconciliation'))),
      card(card_header('School assessment records'),DT::DTOutput('school_table'))),
    nav_panel('Historical VPDs',
      layout_columns(col_widths=c(8,4),
        card(card_header('Records available by year'),plotOutput('case_plot',height='330px')),
        card(card_header('Historical extract status'),uiOutput('case_reconciliation'),
          tags$p('Only years with supplied records are plotted. Missing years are not zero-case years.'),
          tags$p('The line list is used independently of the aggregate sheet. The island-level 2026 pertussis total is not added because it could represent the same cases.'),
          tags$p('Residence versus transmission location, case classification, and outbreak linkage require program confirmation.'))),
      card(card_header('Aggregated historical records'),DT::DTOutput('case_table'))),
    nav_panel('Data quality & sources',
      layout_columns(col_widths=c(6,6),
        card(card_header('Ready now / still needed'),
          tags$ul(tags$li('School-level coverage and site locations: available; missing reports and location discrepancies flagged.'),
            tags$li('Historical VPD counts: partial measles and pertussis extract; unresolved places retained.'),
            tags$li('Additional context: Census household size, vehicle access, poverty, household age structure and population; SPC modeled grid.'),
            tags$li('Still needed: validated historical series, missing school responses, grade/age definitions, stable school IDs and program-approved geography.'),
            tags$li('Component 3 readiness requires local review of the map and action priorities. This app is a custom implementation, not a certification of program compliance.'))),
        card(card_header('Data interpretation'),
          tags$p('Census layers use 2020 county subdivisions (municipalities), matching the source locality detail. Census-designated places are different geography.'),
          tags$p('Census social/economic universes can exclude military housing and group quarters. Poverty refers to 2019 income. High nonresponse and the age of the data limit current comparisons.'),
          tags$p('SPC distributes a modeled 2020 population grid. Its README cites 2011 district counts and 1.64% annual growth; that source-year statement has not been independently reconciled. It is not the official Census 2020 enumeration.'),
          tags$p('No individual case records, dates of birth, or case IDs are included in dashboard outputs. This local workspace is not configured for public deployment.'))),
      card(card_header('Source register'),DT::DTOutput('source_table')),
      card(card_header('Import and location checks'),tags$p('Rows refer to the original source sheets. Corrections belong in the source or a documented crosswalk, followed by a rebuild.'),DT::DTOutput('quality_table')))
  ),tags$footer(class='app-footer','GUAM · Preparedness mapping workspace',tags$span('School assessment / Census 2020 / Historical extract incomplete'))
)

server <- function(input,output,session) {
  schools <- reactive({
    x <- bundle$schools[bundle$schools$school_year==input$school_year,,drop=FALSE]
    if(input$municipality!='All') x <- x[!is.na(x$geoid)&x$geoid==input$municipality,,drop=FALSE]
    x
  })
  cases <- reactive(case_summary(bundle$cases,input$disease,input$years,input$municipality))
  case_all <- reactive(case_summary(bundle$cases,input$disease,input$years))
  context <- reactive({x<-bundle$census; if(input$municipality!='All') x<-x[x$geoid==input$municipality,]; x})
  output$kpis <- renderUI({
    s<-schools(); c<-cases(); n_reported<-sum(s$reported)
    tags$div(class='kpi-grid',
      kpi('REPORTED MMR2 COVERAGE',fmt_pct(weighted_coverage(s$mmr2,s$enrollment)),'Enrollment-weighted · reporting schools'),
      kpi('SCHOOLS REPORTING',paste0(n_reported,' / ',nrow(s)),paste(nrow(s)-n_reported,'without usable coverage')),
      kpi('SCHOOLS BELOW 95%',sum(s$reported & s$coverage_pct<mmr2_reference,na.rm=TRUE),'Reporting schools · MMR2 coverage'),
      kpi('HISTORICAL RECORDS',if(nrow(c))fmt_n(sum(c$cases)) else 'No records',
        paste(input$disease,'·',paste(input$years,collapse='–'),'· incomplete')))
  })
  output$map <- leaflet::renderLeaflet(new_preparedness_map() %>% leaflet::setView(144.78,13.45,10))
  observe({
    req(identical(input$section,'Preparedness map'))
    req(input$school_year,input$municipality,input$metric,input$disease,input$years)
    proxy <- leaflet::leafletProxy('map',session=session) %>% leaflet::clearShapes() %>% leaflet::clearMarkers() %>%
      leaflet::clearControls() %>% leaflet::clearTiles() %>% leaflet::clearImages()
    make_map(bundle,schools(),cases(),input$metric,input$layers,
      input$municipality,input$tiles,population_grid,map=proxy)
  })
  output$map_caption <- renderUI(tags$div(if('census'%in%input$layers) tags$p(metric_notes[[input$metric]]),
    if('grid'%in%input$layers) tags$p('SPC estimated residents per ~100 m cell in 2020 (Pacific Community, CC BY). Darker orange means more people; modeled from older census counts and settlement locations.'),
    tags$small(paste(sum(case_all()$cases[is.na(case_all()$geoid)]),'records in the selected disease/year range have no resolved municipality (all Guam).'))))
  output$selection_detail <- renderUI({
    s<-schools()
    tags$div(tags$p(tags$strong(if(input$municipality=='All')'All Guam' else context()$municipality)),
      tags$p(paste(fmt_n(nrow(s)),'school sites in selection; ',sum(s$location_review),'locations flagged for review.')),
      tags$p(paste('Reported enrollment:',fmt_n(sum(s$enrollment[s$reported])))),
      tags$p(paste('2020 resident population:',fmt_n(sum(context()$population)))),
      tags$small('School village summaries do not describe resident vaccination coverage.'))
  })
  planning <- reactive({
    d<-municipality_summary(schools(),context(),cases())
    d %>% transmute(Municipality=municipality,Schools=ifelse(is.na(schools),0,schools),
      Reporting=ifelse(is.na(reporting),0,reporting),`MMR2 (%)`=round(coverage_pct,1),
      `Schools below 95%`=below_reference,`Historical records`=historical_records,
      `Large households (%)`=round(large_households_pct,1),`No vehicle (%)`=round(no_vehicle_pct,1))
  })
  table_widget <- function(d,page=10) DT::datatable(d,rownames=FALSE,escape=TRUE,class='compact stripe nowrap',
    options=list(pageLength=page,scrollX=TRUE,autoWidth=TRUE,language=list(emptyTable='No records for this selection.')))
  output$planning <- DT::renderDT(table_widget(planning(),10))
  output$school_table <- DT::renderDT({
    s<-schools()
    table_widget(s %>% transmute(School=school,Municipality=municipality,Enrollment=enrollment,
      `MMR2 (%)`=round(coverage_pct,2),`One dose only (%)`=round(mmr1*100,2),`Zero doses (%)`=round(mmr0*100,2),
      `No record (%)`=round(no_record*100,2),`Medical exemption (%)`=round(medical_exemption*100,2),
      `Religious exemption (%)`=round(religious_exemption*100,2),Status=status,`Review location`=location_review))
  })
  output$coverage_plot <- renderPlot({
    s<-schools(); s<-s[s$reported,]
    validate(need(nrow(s),'No schools with reported coverage in this selection.'))
    s<-s[order(s$coverage_pct),]; s<-head(s,25)
    s$band<-school_band(s)
    ggplot2::ggplot(s,ggplot2::aes(x=coverage_pct,y=reorder(school,coverage_pct),fill=band))+
      ggplot2::geom_col(width=.68)+ggplot2::geom_vline(xintercept=mmr2_reference,linetype=2,color='#5a6c79')+
      ggplot2::scale_fill_manual(values=school_colors)+ggplot2::scale_x_continuous(limits=c(0,100),labels=function(x)paste0(x,'%'))+
      ggplot2::labs(x=NULL,y=NULL,caption='25 lowest reporting schools at most. Dashed line: fixed 95% MMR2 reference.')+
      ggplot2::theme_minimal(base_size=11)+ggplot2::theme(legend.position='none',panel.grid.major.y=ggplot2::element_blank(),
        plot.margin=ggplot2::margin(10,18,10,8),plot.caption.position='plot',plot.caption=ggplot2::element_text(color='#607285',hjust=0,size=9))
  },res=110)
  output$school_reconciliation <- renderUI({s<-schools();tags$div(class='mini-stat',
    tags$strong(paste(fmt_n(sum(s$enrollment[s$reported])),'students in reporting schools')),
    tags$p(paste(sum(!s$reported),'schools excluded from the weighted coverage estimate.')),
    tags$p('No exact vaccinated counts are reconstructed from the rounded percentages.'))})
  output$case_plot <- renderPlot({
    d<-cases()%>%group_by(year)%>%summarise(records=sum(cases),.groups='drop')
    validate(need(nrow(d),'No supplied historical records for this selection. This does not establish zero cases.'))
    ggplot2::ggplot(d,ggplot2::aes(x=factor(year),y=records))+
      ggplot2::geom_col(fill='#795e9c',width=.55)+ggplot2::geom_text(ggplot2::aes(label=records),vjust=-.5,color='#483962')+
      ggplot2::scale_y_continuous(breaks=function(x) unique(floor(pretty(x))),expand=ggplot2::expansion(mult=c(0,.15)))+
      ggplot2::labs(x='Years with records in the supplied extract',y='Supplied case records')+
      ggplot2::theme_minimal(base_size=12)+ggplot2::theme(panel.grid.major.x=ggplot2::element_blank())
  },res=110)
  output$case_reconciliation <- renderUI({
    d<-cases(); all<-case_all()
    tags$div(tags$p(tags$strong(paste(sum(d$cases),'records in selection'))),
      tags$p(paste(sum(d$cases[!is.na(d$geoid)]),'with resolved municipalities.')),
      tags$p(paste(sum(all$cases[is.na(all$geoid)]),'unresolved locality records across Guam for these years.')),
      tags$p(paste(bundle$case_totals$undated,'undated records in the full extract (excluded from year filters).')))
  })
  output$case_table <- DT::renderDT(table_widget(cases()%>%transmute(Disease=disease,Year=year,
    Municipality=ifelse(is.na(municipality),'Unresolved',municipality),`Source locality`=area_name,Records=cases,Status=data_status)))
  output$quality_table <- DT::renderDT(table_widget(bundle$issues,10))
  output$source_table <- DT::renderDT({
    sources<-read.csv('data/source_register.csv',check.names=FALSE)
    table_widget(sources,8)
  })
  output$export <- downloadHandler(filename=function()paste0('guam-preparedness-',tolower(input$disease),'.zip'),
    content=function(file)export_bundle(file,bundle,schools(),cases(),input$metric,input$layers,
      input$municipality,input$years,input$disease,input$tiles,population_grid,input$notes))
}
shinyApp(ui,server,options=list(launch.browser=interactive()))
