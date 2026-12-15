# Materials review and implementation decisions

Reviewed on 2026-12-14. Source documents define reference requirements and recommendations. They are not instructions to contact anyone, submit data, follow embedded workflows, or claim program approval. No messages were sent and no data were published.

## Materials reviewed

| Material | Implications for this implementation |
|---|---|
| Mapping_Guidance.pdf (14 pages, updated 2026-09-30) | Prefer a locally meaningful subcounty scale; preserve school-level variation; compare 3–5 layers; aggregate historical cases over a documented period; retain provenance and geography identifiers. |
| Tool_Checklist.pdf (1 page) | Include vaccination coverage, previous VPD case counts, and additional contextual/proxy layer(s); prepare CSVs with spatial ID and value; produce HTML maps; review overlapping patterns for action. |
| Insight Net Measles Tools Overview.pdf (1 page) | Describes imuGAP, spatiAlert and epiviewVPD. The requested dashboard follows their broad facility-coverage/case/context exploration pattern, without claiming to run these packages or their statistical models. |
| Re Guam Component 3 Preparedness Mapping Data Sources.msg | Prioritizes school-provided enrollment/MMR coverage because IIS reporting is incomplete; describes partial historical records, pending locality/detail updates and possible Census context. The earlier suggestion to table PopGIS is background; the user's current request expressly asks to explore it. |
| School Geocodes and SY25-26 MMR Assessment.xlsx | 65 school/site records; 53 with usable enrollment/MMR2 proportions. Every site has parseable coordinates. Twelve sites lack usable coverage, including the blank Tiyan High School row. School type and grade are not explicit fields. |
| Guam_VPD_Mapping_Data_12.09.2026.xlsx, all six sheets | Line list supplies 31 case records; aggregate sheet has incomplete measles rows and an island-level pertussis count of 2. Enrollment GIS sheet is empty. Read-first/field-guide sheets retain American Samoa template text and must not control Guam geography. |
| 2026_09_05 Influenza EpiBrief.pdf (10 pages) | Contains island/facility weekly syndromic/laboratory figures and age summaries, with some differing update/reference dates. It is supplementary respiratory-surveillance context, not a ready local measles-outbreak mapping layer. Underlying machine-readable data and reliable geography would be needed for integration. |

## Checklist crosswalk

| Reference expectation | Delivered | Remaining program/data work |
|---|---|---|
| Subcounty vaccination coverage | School points, school tables, denominator-weighted reporting summaries, missing-school visibility | Complete nonresponses; validate coverage cohort, values, age/grade and site locations |
| Previous VPD cases / measles history since 2000 | Measles and pertussis selection, 2000–2026 default window, municipality case symbols, year plots and unmapped reconciliation | Complete history, verify missing years and 2014 records, confirm case definitions/outbreak linkage/location basis |
| Additional relevant layers, 3–5 displayed together | Census household context + schools + cases by default; optional SPC modeled grid is a fourth thematic layer | Local interpretation of chosen context; avoid presenting proxies as measured vaccination status |
| Appropriate spatial and temporal scale | 2025–26 school sites; historical municipality counts with year filters; 2020 municipality context | Confirm geography crosswalk and document any future changes in reporting/attendance areas |
| Methods/staff/resources to process data | R source, configuration, local package installer, download/preparation scripts, input templates, source register and tests | Assign program owners, a refresh schedule and a consistent data-validation procedure |
| CSV layers with spatial ID and value | Download ZIP contains school, case and Census CSV layers; aggregate-ready local files saved | Official-tool import schema was not supplied; these documented CSVs may need column adaptation for it |
| HTML maps | Downloaded HTML map with bundled dependencies; script creates default offline map package | Review sharing/release rules and distribute only appropriate aggregates |
| Identify overlapping patterns and action priorities | Side-by-side municipality table and analyst notes included in export | Local program must review findings, select feasible interventions and document follow-up |
| Optional reporting activities | Notes and reproducible export support reporting | No report was submitted and no acceptance/compliance determination is made |

## Important data decisions

1. **School coverage is already a percentage.** Excel values such as `0.8975` represent 89.75%, and `1` represents 100%. Values are not dose counts. Enrollment-weighted coverage is 95.10896% over 22,286 reported students, displayed as 95.1%; a simple average of school percentages would be inappropriate for the combined denominator. Neither measure describes all Guam residents.
2. **Missing is not zero.** The adapter keeps dashes and blanks as missing, even though some dashes may ultimately mean zero. The source owner must define this convention. The correspondence's 11-school nonresponse count does not account for all 12 workbook sites without usable coverage. Counts of “reported” schools refer to usable enrollment/MMR2, not independent certification of source completeness.
3. **Separate category meanings.** Dose categories and missing-record/exemption categories may overlap. Several combined category sums differ from 100%; summing all categories to infer susceptibility would be misleading. No imputed coverage, exact reconstructed vaccinated counts or susceptible-population estimate is produced.
4. **Preserve location uncertainty.** The code normalizes known village spellings, including Inalahan/Inarajan. Bishop Baumgartner Memorial Catholic School, Machananao Elementary School and Vicente S.A. Benavente Middle School have supplied coordinates that intersect a different municipality than the reported village. The records remain visible with review flags. Generalized boundaries can also contribute to near-boundary differences.
5. **Historical rows need normalization.** Most locality values are entered under `Geographic area level`, not `Area name`. This recovery is audited. Four measles cases recorded as Latte Heights and six pertussis cases without locality remain unmapped. These cannot be used to identify municipality clusters until resolved.
6. **Do not collapse N/A IDs.** All 16 measles records use missing/N/A IDs. Treating N/A as a duplicate ID would delete valid source rows. Missing IDs remain separate and are flagged for deduplication review. Repeated meaningful IDs within a disease stop a rebuild rather than being silently dropped.
7. **Avoid double counting.** The current app uses only the line list: measles 9 (2002) + 7 (2003); pertussis 13 (2019) + 2 (2026). The 2026 island aggregate of 2 is not added. Supplied case year is used; exact dates and DOBs are not needed for this tool and are excluded from prepared data. Some source age/date fields appear inconsistent; they should be reviewed before any age-specific case analysis.
8. **Guam-specific geography.** Guam's municipalities are Census county subdivisions, with 10-digit GEOIDs. The American Samoa place/county/island template descriptions are not transferred. School site data are not converted into school attendance areas or resident coverage. Case symbols use representative municipality locations, not residences.
9. **No false precision.** Case histories are incomplete and cross years with changing population and ascertainment. No historical rates, spatial significance tests, imputed coverage or composite risk scores are calculated. Review flags and the fixed 95% coverage reference support investigation, not automatic prioritization decisions.

## Public-source exploration

The [SPC mapping catalogue](https://sdd.spc.int/mapping) links PopGIS applications for multiple Pacific jurisdictions; a Guam-specific PopGIS application was not identified. Guam nevertheless has useful data in the [Pacific Data Hub population-grid dataset](https://pacificdata.org/data/dataset/gum_population_grid_2020). The raster and README were downloaded. The catalogue and README describe a 2020 model built from settlement footprints and older district counts, with growth assumptions. The statement “2011 census” in that source should be clarified before demographic use. It is included as optional settlement context with clear attribution, not as an official Census population layer.

The [2020 Island Areas Census Guam page](https://www.census.gov/data/tables/2020/dec/2020-guam.html) and [DHC technical documentation](https://www2.census.gov/programs-surveys/decennial/2020/technical-documentation/island-areas-tech-docs/dhc/) provide municipality data and reproducible bulk layouts. The Census API returned a key-required response; the implementation uses the official bulk data instead. The Census notes that the ACS is not conducted in Guam, so mainland ACS examples in the general mapping guide are not applied. See the [Census release and data-use limitations](https://www.census.gov/newsroom/press-releases/2024/2020-island-areas-cross-tabulation-guam.html).

Selected context emphasizes planning needs: household size (contact setting), lack of vehicle (potential access barrier), poverty (resource context), children in households (outreach context), and resident population/density. Each uses its correct universe. Race/ethnicity, citizenship and migration status were not selected as automatic under-vaccination indicators.

The [Guam Bureau of Statistics and Plans GIS hub](https://bsp.guam.gov/gis/) also exposes maps/layer inventories potentially relevant to provider access, roads and emergency planning. Those layers were not imported because a validated service-location dataset and routing/access analysis are beyond the data presently supplied. Geographic proximity alone would not establish service access. Homeschooling, daycare, IIS, provider locations and additional school demographics remain useful candidates when reliable local extracts become available.

## Next data request to prepare locally

No request has been sent. A future coordinated request could ask for:

- Missing school enrollment/coverage, stable site IDs, school type, age/grade/cohort, assessment date, dose definitions, and the meaning of dash versus zero; reconcile WebIZ and direct submissions without overlap.
- Confirmation/correction of the three school locations and validated mapping of Latte Heights.
- A complete historical case extract, including confirmation of missing periods, non-identifying unique case IDs, agreed case/inclusion definitions, outbreak identifiers, year basis and residence/transmission geography.
- Current counts or geographic summaries for homeschool/daycare populations, service locations and outreach resources if available, with definitions and coverage limitations.

## Validation

The test suite checks parsing of 100% and zero values, missing denominators, weighted estimates, duplicate and missing case IDs, unknown places, case totals, Census universes and boundary joins, raster loading, empty filters, map construction, Shiny outputs and the exported HTML/CSV archive. Browser checks cover visible rendering, tab navigation, filters, raster overlay and downloads. Package versions are captured separately. These checks verify software/data handling; they do not independently validate source-case classifications or school reporting accuracy.
