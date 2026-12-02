# Risk and Rainfall: Specification Sensitivity in Estimating Smallholder Risk Preferences

Reece Branham, Anna Josephson, and Jeffrey D. Michler

This repository contains data preparation and empirical analysis code for a study of how the measurement of rainfall affects estimates of smallholder risk preferences. The analysis combines LSMS-ISA household and agricultural survey data with six rainfall products and uses a moment-based approach to recover risk-aversion and downside-risk parameters. The current manuscript focuses on Ethiopia, Malawi, and Nigeria; the repository also contains legacy cleaning code for Niger, Tanzania, and Uganda.

The code builds on the [Weather and Agriculture project](https://osf.io/8hnz5/), which investigates the integration of weather and socioeconomic data.

## Replication

Stata is the primary language. `projectdo.do` is the master do-file and the required entry point for the replication workflow. Once dependencies and authorized data are in place, the intended workflow is to run the master file to generate all approved analytical outputs.

### Prerequisites

1. Clone this repository and install Stata. The master file currently specifies `version 18`; individual scripts include later Stata version headers. Use a Stata installation compatible with the scripts being run.
2. Obtain the relevant LSMS-ISA data from the [World Bank Microdata Library](https://microdata.worldbank.org/) subject to the applicable access and use conditions. The broader [LSMS-ISA project](https://www.worldbank.org/en/programs/lsms/initiatives/lsms-ISA) and [OSF site](https://osf.io/8hnz5/) provide supporting information.
3. Obtain authorized access to the harmonized LSMS inputs and household-linked rainfall data required by the scripts. Confidential underlying weather data are held by the World Bank and are not publicly distributed in this repository. Contact Jeffrey D. Michler or Anna Josephson regarding access to permitted de-identified intermediate data.
4. In the setup section of `projectdo.do`, configure the local repository (`$code`) and external output/data directory (`$data`). The master uses the preserved April 2025 source tree for thesis replication. On the configured Windows machine this is the corresponding Dropbox `weather_and_agriculture` tree; a different preserved source root can be supplied as the third master-file argument. Keep machine-specific settings at this level. Required historical inputs include the prepared country-wave files under `lsms_risk_ag_data/merged_data/`, the processed `lsms_base/weather/weather.dta`, and Ethiopia's preserved `regression_data/ethiopia/eth_complete_debug.dta`.
5. Install the required Stata packages. The master file's optional `$pack` switch controls package installation and updates, including blindschemes, mdesc, estout, distinct, winsor2, unique, palettes, catplot, colrspace, carryforward, missings, coefplot, WeatherConfig, and xfill. Review the installation block and any additional dependencies in the scripts before using it. The existing legacy R table scripts require R only if those scripts are part of the selected replication path.

Run in Stata from the configured repository:

```stata
do projectdo.do
```

The default `all` stage assembles country panels from preserved wave inputs, runs the three country estimation/visualization files and validates the resulting specification grids. Ethiopia uses nitrogen, while Malawi and Nigeria use total fertilizer. Regenerated result datasets and PNG/EPS figures use the `_replication` suffix, preserving the original thesis artifacts. All production bootstraps request 1,000 replications with seed 2045 and record successful and failed draws. The historical NGA run contains failed draws in six specifications, with as few as 212 successful draws; reproducing its figures preserves that inference and checks the counts against the April log. This is historical replication, not a correction of those numerical failures. Logs remain in the existing external data tree.

Country stages are `mwi`, `eth` and `nga`; `validate` checks completed outputs. For example, `do projectdo.do mwi 1000` runs Malawi through the master. A repetition count of 0 selects a point-estimate diagnostic; smaller diagnostic bootstrap counts write `_diagnostic` outputs and are not final inference. The explicit `prepare` stage rebuilds wave data from the later harmonized base and raw survey inputs; those data need not reproduce the historical thesis panel. Confidential weather cleaning remains disabled. The historical Ethiopia debug input is an authorized prerequisite; its missing original construction is not claimed to have been recovered.

**Current validation status:** Verified locally on 2 December 2026 through the master preparation stage, full country runs requesting 1,000 draws per specification, and aggregate validation. All 54 ETH, 84 MWI and 84 NGA specifications and six PNG/EPS figure pairs were regenerated. ETH/NGA coefficients and bootstrap SEs match the preserved results exactly at stored precision; MWI matches the published Table 4.2 ranges and Figure 4.2. All six figures visually match the thesis references, with higher-resolution PNG exports. Historical NGA failed draws are recorded as described above. The research team accepted the analytical baseline at `03ff8a300a6322dc54d8d6aca919baa48fb91571`, which is on GitHub main.

### Task 4 estimator comparison

Run `projectdo.do` from the analysis worktree and supply its absolute path as the fourth argument. Use an empty third argument for the configured preserved source tree.

```stata
do projectdo.do analysis 0 "" "path/to/analysis/worktree"
do projectdo.do analysis_nga 2 "" "path/to/analysis/worktree" household
do projectdo.do analysis_audit 100 "" "path/to/analysis/worktree"
```

The `analysis` stage fits all three countries. Use `analysis_eth`, `analysis_mwi` or `analysis_nga` for a single country. The point estimate comparison joins the read-only Task 1 `*_results_replication.dta` files by specification and writes `*_results_analysis_points.dta`. A positive repetition count uses the full-procedure bootstrap with seed 2045 and a fixed standardization scale. The fifth argument selects `household` or `ea` resampling and defaults to the household diagnostic. The bootstrap outputs and logs carry the unit and repetition count in their names. `analysis_audit` replays the six historical Nigeria systems with failed draws. It uses the requested number of historical row resamples and logs the return codes.

Task 4 reads the accepted Malawi and Nigeria panels and the preserved Ethiopia debug panel. It uses `xtivreg2`, `ivreg2` and `ranktest` for conditional first-stage diagnostics. Candidate estimates are on the standardized production-value scale and in USD per hectare units. The bootstrap compares the two procedures on matched eligible observations within each specification and draw. The two-draw command checks execution. Production inference requires approval of the cluster unit and replication count.

## Repository structure

```text
lsms_risk_ag/
    projectdo.do                   master setup and replication entry point
    compile-clean_rb.do            legacy compilation code
    ethiopia/                      country and wave-specific cleaning code
    malawi/                        country and wave-specific cleaning code
    niger/
    nigeria/
    tanzania/
    uganda/
    analysis/                      earlier regression and visualization code
    replication/                   risk-specific estimation and output code
    AGENTS.md                      implementation and code-style instructions
    RESEARCH_PLAN.md               analysis priorities
    DECISIONS.md                   methodological decision log
```

Retain the existing country-specific directory layouts and script relationships. The alternatives in `replication/coef_plots_alternatives/` are archived versions from an earlier branch reconciliation, not an additional approved replication pipeline.

## Data and output directories

Keep data, logs, and generated analytical outputs outside the repository, under the existing `$data` root. For example, current risk-specific scripts reference the following layout:

```text
weather_and_agriculture/           $data
    raw_lsms_data/                 original survey inputs
    lsms_base/
        countries/                 harmonized country data
        weather/                   household-linked weather inputs
    lsms_risk_ag_data/
        refined_data/              country/wave-specific inputs
        merged_data/               country/wave merged data
        regression_data/           country-level analysis panels and logs
        results/                   estimates, tables and figures
```

Some older scripts also reference `household_data/`, `weather_data/`, `results_data/`, and `output/paper/`. Use the actual approved scripts to determine required inputs and output locations; do not duplicate data simply to recreate legacy directory structures. Retain only data and outputs needed for replication. Do not commit raw or restricted data, local logs, or temporary files.

## Code conventions

All new code must be in Stata and follow the [house style](https://jdavidm.github.io/learn-stata/materials/02-house-style/). Python or other languages require an explicit justification that the task cannot be done in Stata and prior approval. Any approved exception must preserve the project's conventions and run through `projectdo.do`.

Preserve the existing within-file structure, script hierarchy, file naming and data paths. Extend existing code rather than creating redundant scripts. Keep validation tests temporary, remove their scripts and artifacts after verification, and retain necessary checks in the production code. See [AGENTS.md](AGENTS.md) for the complete implementation requirements.

## Related research and contributors

Related repositories from the broader Weather and Agriculture project:

- [Estimating the Impact of Weather on Agriculture](https://github.com/jdavidm/weather_project)
- [Privacy Protection, Measurement Error, and the Integration of Remote Sensing and Socioeconomic Survey Data](https://github.com/AIDELabAZ/privacy_protection)
- [The Mismeasure of Weather](https://github.com/AIDELabAZ/mismeasure_weather)
- [Weather variable selection](https://github.com/AIDELabAZ/weather_metrics)

The underlying data-curation and cleaning work also draws on contributions from Talip Kilic, Siobhan Murray, Brian McGreal, Alison Conley, Emil Kee-Tui, Rodrigo Guerra Su, Jacob Taylor, and Kieran Douglas, as credited in the original repository README.

For questions about the code or data access, contact Jeffrey D. Michler (jdmichler@arizona.edu) or Anna Josephson (aljosephson@arizona.edu).
