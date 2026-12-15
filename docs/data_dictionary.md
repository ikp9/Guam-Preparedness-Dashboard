# Data dictionary and calculations

## School input

The current workbook adapter reads `school_test` from the supplied school workbook. Its vaccine cells are Excel percentage-formatted fractions. It creates the standard fields below. Original source files remain unchanged.

| Field | Meaning / validation |
|---|---|
| school_id | Persistent local site ID; unique within school_year. Initial adapter derives a name-based ID, not an NCES code. |
| school | Site name |
| school_year | Text school-year label, e.g. 2025-26 |
| village_reported | Supplied school locality; joined to Census municipality via explicit spelling aliases |
| longitude, latitude | WGS84 decimal degrees; original degree/direction strings parsed by adapter |
| enrollment | Positive integer denominator; invalid/missing values excluded from summaries |
| mmr2 | Proportion reporting two MMR doses, from 0 to 1 |
| mmr1 | Proportion with only one MMR dose, from 0 to 1 |
| mmr0 | Proportion reporting no MMR doses, from 0 to 1 |
| no_record | Proportion without an immunization record; not necessarily unvaccinated |
| medical_exemption, religious_exemption | Reported proportions; potential overlap with other categories |
| source | Origin of assessment (school, WebIZ, etc.); only one reconciled record per site/year |
| cohort | Denominator age/grade definition; initial source supplies no breakdown |

Blank or dash means unknown, not zero. Standard CSV vaccination values must be fractions; out-of-range numeric values stop the CSV import. An explicit `0` is retained. Missing enrollment or MMR2 prevents inclusion in weighted coverage; the school remains in tables/maps. Source percentages are already rounded, so the application does not reconstruct exact vaccinated counts.

Weighted MMR2 coverage = `100 * sum(mmr2 * enrollment) / sum(enrollment)` over rows with both a valid proportion and positive enrollment. Missing schools are excluded from both sums. School populations can overlap communities and do not share a Census population denominator. Missing coverage does not imply low coverage.

The operational reference is fixed at 95% for school counts, municipality summaries, the chart's dashed line and export notes. It is a screening aid chosen for this implementation, not a requirement imposed by the supplied checklist or a clinical determination of immunity. Map and chart colors use unrounded coverage: below 90% red, 90% to below 95% yellow, 95% through 100% green, and non-reporting schools gray. The denominator combines reported ages/grades; younger-child schedules and cohort differences must be considered locally.

School site coordinates are tested against 2020 generalized municipality polygons. Reported school village controls summary-table grouping. Coordinates control point placement. Mismatches are flagged rather than moved. Source aliases include Ordot-Chalan Pago → Chalan Pago-Ordot and Inalahan → Inarajan. Three supplied school sites currently fall in a different polygon than their reported village; location review is necessary before detailed site planning. No attendance-area boundaries or student residences are inferred.

## Historical case input

The current adapter reads only `1 VPD Linelist`. The alternative aggregate sheet is not summed with it. Future `standard_csv` input uses:

| Field | Meaning |
|---|---|
| case_id | Non-identifying unique person-case code; uniqueness is checked within disease. Missing N/A IDs remain separate rows. |
| disease | One diagnosis per row; whitespace/case normalized |
| year | Agreed case year; must be an integer from 1900 through the configured source snapshot year. Missing/invalid years retained as undated but excluded from year-filtered maps. |
| area_name | Municipality or documented locality |
| geoid | Optional text, 10-digit 2020 Guam county-subdivision GEOID. Conflicting names/IDs remain unmapped. |

Only the named fields are retained by the importer. Do not include names or DOBs in future mapping extracts. Decide the case definition, outbreak inclusion rule, time basis and residence/transmission basis with Epidemiology before interpreting a completed series.

For the supplied workbook, `Geographic area level` contains locality names while `Area name` is blank. The adapter recovers that locality text, records an audit issue and matches only known municipality aliases. Latte Heights remains unresolved rather than being assigned to a municipality by guesswork. The historical field guide still contains American Samoa template content; those geography rules are not applied to Guam.

Case output contains disease, year, municipality GEOID/name, source locality and aggregated count. No case ID, DOB, report/onset date or narrative note is retained. Missing municipalities are retained in the all-Guam total and a separate reconciliation. A municipality filter selects only resolved records for that municipality; the all-Guam unresolved total remains visible separately. Empty areas/years are not filled with zero, and no historical incidence rates are calculated. Validated aggregate-format ingestion would need an explicit non-overlap and period-selection contract; it is intentionally not an automatic merge path here.

## Census context

Source: 2020 Island Areas Census, Guam DHC bulk files. Summary level 060, geographic component/variant 00, characteristic iteration 000. Code `6601000000` is the non-municipal remainder and is excluded; the 19 municipality population totals reconcile to the full Guam population. Joins use string GEOIDs, not names. Source pipe-delimited columns are obtained from Census's Guam matrix workbook and geography-header workbook; the importer does not guess column positions.

| App variable | Numerator / value | Denominator / universe |
|---|---|---|
| population | P0010001 | Total resident population (P1); 153,836 across municipalities |
| density | P0010001 | Geographic header AREALAND / 1,000,000, in land km² |
| large_households_pct | HBG0010006 + 0007 + 0008 | HBG0010001: all occupied housing units (HBG1), 43,381 island-wide |
| no_vehicle_pct | HBG0260003 + HBG0260010 | HBG0260001: occupied housing units excluding military housing |
| poverty_pct | PBG0730002 | PBG0730001: people in households for whom poverty status is determined, excluding military housing; income year 2019 |
| children_households_pct | PCT0020003 through 0006 + 0027 through 0030 | PCT0020001: people in households, 149,444 island-wide; group quarters excluded |

Shares multiply the ratio by 100. Non-positive or missing denominators yield missing values. Negative Census sentinel values and period/blank missing values are retained as missing. Counts and denominator fields are kept in `census_municipalities_2020.csv`, with variable labels/segment positions in `census_variables.csv`.

The app presents these as planning context, not proof that any socioeconomic group is under-vaccinated. It calculates no composite risk index. Socioeconomic tables have different universes from P1 and should not be divided by total island population. The Census notes pandemic-era nonresponse and exclusions; these are older baseline characteristics rather than current estimates.

## SPC context

`spc_population_2020.tif` is a 502 × 542, EPSG:4326 grid. The resource describes approximately 100 m cells (0.001° resolution). Values represent modeled residents per cell; missing cells are not independently verified empty areas. Rendering uses nearest-neighbor projection to avoid smoothing counts into spurious fine-scale estimates. The published README cites Facebook settlement footprints, district population from “2011 census” and 1.64% annual growth through 2020. Preserve this statement as source metadata; the Census-year discrepancy is unresolved. Do not use the grid for official 2020 population totals, school denominators, precise household locations or incidence.

Attribution: Pacific Community (SPC), Statistics for Development Division; Creative Commons Attribution. Source: https://pacificdata.org/data/dataset/gum_population_grid_2020. Original methods are retained verbatim in the accompanying source README.
