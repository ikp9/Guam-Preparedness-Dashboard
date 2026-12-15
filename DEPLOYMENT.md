# Deploy to Posit Connect Cloud

The project-root `manifest.json` records the R version, package versions and runtime files for this Shiny app. It was generated with `rsconnect::writeManifest()`. The primary file is `app.R`.

## Publish from GitHub

1. Extract `output/guam-connect-cloud.zip` into a clean deployment folder. Keep its directory structure intact; `app.R` and `manifest.json` belong at the root.
2. Add the extracted files to the GitHub repository and branch you intend to deploy. The ZIP contains the prepared school coverage and aggregated historical case data, including small counts; choose repository and app visibility appropriate for those data. Raw workbooks, case line lists, local package libraries and credentials are excluded.
3. In Connect Cloud, choose **Publish > Shiny**, select that repository and branch, and choose **app.R** as the primary file.
4. Publish and inspect the build log. The manifest specifies R 4.4.3 when generated with the verified local R 4.4.3 installation.

Do not upload just `manifest.json`: the app needs every runtime file it lists. In particular, include `data/processed/dashboard.rds`. The development repository deliberately ignores that directory, so an ordinary Git commit from the development folder will omit it. The clean deployment ZIP includes it and does not contain the development `.gitignore`.

If you publish the existing development repository instead, explicitly add the prepared bundle after reviewing its contents:

```powershell
git add -f data/processed/dashboard.rds
```

Also include the code, public data and `manifest.json`. Selecting `scripts/run_app.R` as the primary file would use local-only launch settings; select `app.R`.

## Regenerate after code, package or data changes

From the original project directory, with the intended R version active:

```r
source("scripts/write_manifest.R")
```

This refreshes prepared data when the raw workbooks are present, writes the manifest, and creates `output/guam-connect-cloud.zip`. It does not publish or push anything. The helper requires `rsconnect` locally; it is not an application runtime dependency. If needed, run `source("R/bootstrap.R")`, then `install.packages("rsconnect", lib=dashboard_library())` before generating the manifest.

Runtime code uses the prepared bundle and the included SPC grid. It does not install packages or fetch source data. Connect Cloud supplies the package library; runtime caches and exports use temporary storage. Local RStudio **Run App** and the startup script retain automatic browser opening.

## References

- [Connect Cloud: R dependency files](https://docs.posit.co/connect-cloud/how-to/r/dependencies.html)
- [Connect Cloud: deploy a Shiny for R app](https://docs.posit.co/connect-cloud/how-to/r/shiny-r.html)
- [Connect Cloud: system and environment variables](https://docs.posit.co/connect-cloud/user/platform/system.html)
