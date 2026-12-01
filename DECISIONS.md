# Research decisions

This log distinguishes decisions explicitly made by the research team, verified repository facts, provisional proposals and unresolved methodological issues. It is not a record of completed estimation. Add dated entries as decisions change; retain superseded decisions and their rationale.

## 2026-12-01: Research organization and priorities

**Approved / established**

- Use a paper-specific ChatGPT project for economic reasoning, research design and interpretation; a local Codex/Work project rooted in this repository for acquisition and implementation; and AERA for late-stage writing.
- Maintain the research agenda and approved methodological decisions in this repository. Keep restricted inputs and private research materials in the authorized research environment, not in Git.
- Initial journal target is AJAE. Do not begin submission-oriented prose revisions before addressing the substantive analyses.
- The original seven-priority sequence in RESEARCH_PLAN.md was subsequently superseded by the replication-first, four-task program below. The deferred items remain in the research plan.
- The existing three-country sample (ETH, MWI, NGA) is not a binding constraint on future analysis. Country selection can change with credible IVs and adequate data support. Do not select countries on favorable estimates or significance.

**Verified repository facts**

- On 1 December 2026, pull request #1 was merged to main at commit 13827ad1a3a4cc352abf2704f8e72f91b0db9a92. At the time this log was initialized, main was the only branch and was protected.
- The reconciliation retained main's versions of conflicting scripts, preserved alternative branch versions in replication/coef_plots_alternatives/, and incorporated nonconflicting changes. See the README in that directory.
- No execution or reproduction of the merged Stata pipeline was verified as part of that reconciliation. The merged tree must not be equated with a validated replication package.

## 2026-12-01: Identification and empirical design

**Established assessment, not final estimator choice**

- The existing excluded instruments require renewed scrutiny. Regional maize prices can enter production value directly; extension can affect other practices; market/road distance can affect other input and output markets; lagged rainfall can affect production and household constraints through channels other than the included inputs. Do not treat the existing set as validated.
- Investigate input-specific regulatory and supply-side changes rather than accepting generic household characteristics or observed local prices as exogenous. Evaluate exclusion for all modeled production moments.
- Work has undertaken country-level IV feasibility investigations. The Tanzania investigation was completed according to the research team; other country assessments have been provided to the research project. Detailed findings, original source inventories and acquisition status remain in the research environment. No new instrument is accepted merely because a report or administrative source exists.
- Rainfall relevance in the production function and IV relevance for input choices are distinct. Country-specific weather variation is relevant to the scientific question, but weak or insignificant rainfall coefficients alone do not establish weak fertilizer/seed instruments.

**Proposed, awaiting approval**

- The original proposal to compare fully synthetic and semi-synthetic Monte Carlo designs and alternative utility objectives was superseded by the later approved synthetic, exact moment-objective scope below.
- Daily matched rainfall differences to characterize product disagreement and inform calibration. No product is designated as true rainfall.
- The diagnostic no-IV, moment-by-moment, shock-contrast and crossed IV/production comparisons in RESEARCH_PLAN.md. Exact specification and inference details require agreement before coding.

**Unresolved**

- Canonical empirical pipeline and reproducibility of the manuscript estimates; differences between archived and active code.
- Correct input quantities and units, improved-seed missingness versus zero use, outliers, sample construction and panel continuity; verify against original LSMS-ISA and harmonization documentation.
- Economic objective, cost and liquidity constraints, treatment of corners, farmer information sets, and the interpretation and units of AP/DS.
- Availability, temporal/geographic linkage, independent variation, exclusion and joint rank of alternative instruments; final country sample.
- Bootstrap of all estimation stages, paired specification comparisons and spatial/assignment-level dependence.
- Choice of final visualizations and manuscript contribution conditional on the results.

## 2026-12-01: Implementation conventions

**Approved by the research team**

- Stata is mandatory for new code unless the required task cannot be done in Stata; Python is an exception, not an alternative default. New Stata code must follow the published house style exactly. Apply a language-appropriate version of that style to an approved Python exception.
- Preserve the existing internal organization of do-files and the relationships between master, country, wave, cleaning, estimation and output scripts. Extend the existing files rather than introducing parallel pipelines.
- All approved analytical work must be executable from projectdo.do, after authorized data and dependencies are configured. No separate manual analytical steps.
- Minimize new scripts, data files and other artifacts. Tests may be written and executed to verify implementation, but temporary tests and their outputs must be removed once verification succeeds. Retain useful production-code checks and concise verification records in existing logs or task summaries.
- AGENTS.md defines the implementation rules. The Python adaptation uses Python's required indentation and syntax while preserving the Stata house style's logical organization.

**Verified limitation**

The existing projectdo.do contains commented-out execution blocks and does not yet connect the risk-specific estimation scripts into a verified end-to-end workflow. The documentation establishes the required standard; it does not establish that replication is currently pushbutton. Canonical pipeline selection and execution verification remain outstanding. No analytical code was changed in this documentation update.

## 2026-12-01: Replication-first implementation sequence

**Approved by the research team**

- Task 1 is the exclusive first priority: restore pushbutton replication of the current draft from projectdo.do, leaving confidential weather-cleaning calls disabled. Debug and repair existing files only; no new repository files and no substantive estimator changes at this stage. Work directly on local main. The research team must review replication evidence and authorize publication under the existing branch protection before subsequent tasks begin.
- Once Task 1 is complete and accepted, Tasks 2-4 run concurrently in separate Codex conversations and branches from the same accepted main commit: Monte Carlo simulations, daily rainfall-disagreement KDE figures, and correction of the estimation methodology. The previous agenda items not included in these four tasks are deferred, not abandoned.
- The requested main/mc_sim, main/sum_diff and main/analysis refs cannot coexist with main in Git. Use mc_sim, sum_diff and analysis instead. Isolate local worktrees and external outputs/logs; do not overwrite baseline artifacts or run concurrent jobs that rewrite the same data.
- Develop the Monte Carlo and daily rainfall-disagreement designs before implementation; their subsequently approved scope and proposed operational details are recorded below. Task 4 has a candidate implementation specification in RESEARCH_PLAN.md based on the supplied methodological assessment. The eventual estimator, moment-specific identification and inference remain subject to review.

**Verified pre-baseline code observation**

The all_models_eth.do, all_models_mwi.do and all_models_nga.do variants in replication/ already construct squared/cubed conditional-mean residuals. The all_models_*_v09.do variants use powers of the standardized outcome; other variants also exist. Which code generated the manuscript is unresolved until Task 1. Do not describe the entire current pipeline as using outcome powers, or infer that the published Mulungu paper contains a coding error from its supplied do-file alone.

**Status:** No Stata code has been run or modified in establishing this sequence. The baseline has not been replicated, the task branches have not been created, and no new estimator or instrument has been validated.

## 2026-12-01: Monte Carlo and rainfall disagreement scope

**Approved by the research team**

- Monte Carlo: choose the fully synthetic stylized DGP and exact mean-variance-third-central-moment objective. Do not implement an empirically calibrated/semi-synthetic DGP or expected-utility optimization in this task. The synthetic experiment does not depend on Task 3.
- Rainfall: use all available daily historical observations for wave 1 in each country; no restriction to growing seasons or estimation sample. Wave 1 only avoids repeating households across waves. Use the daily historical Stata files in the survey-named subdirectory of the wave 1 daily directory, not raw CSVs or older wxsum-refined products.
- Start with one triangular KDE figure per country, containing the 15 signed pairwise differences for the six products, with a zero reference line and explicit exact-agreement share.

**Approved initial implementation details**

RESEARCH_PLAN.md specifies a candidate quadratic moment DGP with analytically solved input choices, a two-point innovation matching the central moments exactly, oracle recovery net of input costs, synthetic rainfall perturbations and matched estimator comparisons. The research team approved the proposed initial numerical parameterization and simulation sizes for the first attempt: theta2 = 0.4, theta3 = -0.15 (AP = 0.8, DS = 0.9), the specified quadratic moment functions and price/instrument equations, 1,000 households, T = 4 and T = 20, 500 Monte Carlo replications per scenario, rho = 0 and 0.5, and the specified rainfall measurement-error scenarios. Validate feasibility, rank and oracle recovery before production runs. Bootstrap precision and runtime settings remain to be established under the approved plan; these are not verified results. The initial target is recovery of known moment-preference coefficients, not recovery of derivatives of an independently specified expected-utility function. A genuine preference-change scenario is deferred until the fixed-preference benchmark is validated.

The research team approved the rainfall disagreement implementation plan. Operational defaults are pairwise-complete household-day comparisons over all available dates, equal household-day weights, six-product common-support checks, fixed signed-difference direction and consistent plot scales/bandwidth conventions. Verify the actual local daily file layout, available countries/products, identifiers and coverage before implementation. The research team reports local data access; ChatGPT has not inspected local files. Use the relative $data/weather_data root in the repository, not personal absolute paths.

**Status:** Initial Monte Carlo and rainfall disagreement plans approved and recorded; no simulation, local data inspection, estimation or figure generation performed. No change to Task 1 precedence or the three-way parallel branch workflow.

## 2026-12-01: Task 1 baseline inspection and stop gate

**Verified locally; baseline not accepted**

- Inspected clean local main at `deb5a50`, fetched origin and confirmed it matches origin/main. Read the implementation rules and house style. No estimation, input definitions, inference settings or production calls were changed; no additional task branches were created.
- The user supplied the target draft, dated November 2026, as `Risk_and_Rainfall__Specification_Sensitivity_in_Estimating_Smallholder_Risk_Preferences.pdf` (SHA-256 `60a4b50527058ef4a6a14ae8d02529b71fbdcca61a38b43ccc5326fedc6381a2`). It differs from the initial local candidate at `$data/lsms_risk_ag_data/paper/literature/Risk_and_Rainfall.pdf` (dated 24 November 2026, SHA-256 `ad89ff4c01a40275066c040d756859ab74fb7bae32f13efee09d03ca1ce46efe`). Rechecked Tables 5-7 against the supplied target; the discrepancies below remain. The attached draft is authoritative for subsequent comparisons.
- Ran `do projectdo.do` in a clean StataNow/MP 19.5 session with code/data roots supplied externally. It completes setup only: all weather, household and analysis execution blocks remain commented out. This is not a successful baseline replication. The current username has no configured root block. The Ethiopia household call points to a missing path, and its existing master still references the former household_code layout; the legacy household masters cannot simply be activated as the risk pipeline.
- Read existing datasets in Stata without saving or overwriting them. The regular ETH/MWI/NGA panels contain 9,276 / 8,351 / 8,809 observations, respectively; `isid hh_id_obs wave` passes for each. The Ethiopia debug input contains 10,393 rows, with 9,170 nonmissing yield ratios. These are input counts, not regression sample counts.
- Existing `eth_results.dta` contains 54 specifications (10/22/22 by model); `nga_results.dta` contains 84 (12/36/36). Nigeria's saved model-level AP/DS ranges agree with Table 7 at four decimals except the Model 3 AP upper endpoint: saved 0.5031878 rounds to 0.5032, while the draft prints 0.5031. This comparison reads pre-existing results; it does not establish which code generated them or reproduce their standard errors.
- Ethiopia's saved Model 1 AP range is [-0.2472843, 0.0364753], whereas Table 5's Overall row prints [-0.7027, 0.2947]. Tables 5 and 6 repeat the same Overall rows despite different product rows. The mismatch is visible in rendered pages 23 and 26; do not tune estimates to match it. Its original cause remains unverified.
- Existing `mwi_results.dta` contains zero observations. The existing `model_comparisons_mwi.smcl` records an interrupted 1,000-replication bootstrap ending in `r(1)`. It is not a complete reference result.
- `all_models_eth.do` reads `eth_complete_debug.dta` and standardizes `nitrogen_kg2 / plot_area_GPS`. A tracked-code search finds the debug filename only as an input, with no generating save command. The regular `eth_append.do` instead saves `eth_complete.dta`, whose current local version lacks nitrogen_kg2 and has different sample coverage. Selecting a replacement or changing the fertilizer variable would be substantive. The all_models files currently specify seed 2045 and 10 bootstrap replications for ETH versus 1,000 for MWI/NGA; these settings were inspected, not changed or validated for the draft.

**Checks and remaining requirements**

Temporary Stata diagnostics outside the repository ran `describe`, `count`, `tabulate`, `tabstat`, `list`, variable-presence checks and household-wave key checks against the existing inputs/results. An initial diagnostic stopped on the empty Malawi result (`r(2000)`); a subsequent run explicitly skipped empty result summaries and completed all three panel checks. Draft text extraction and rendering were used only for inspection. No confidential weather cleaning, household regeneration, estimation or output replacement was run.

Task 1 is stopped under its existing completion gate: obtain the source/version and reproducible construction of the Ethiopia debug input (or an explicitly approved alternative), and resolve or explicitly accept the documented draft/reference discrepancies. A complete Malawi reference output is also needed for numerical validation if available. Do not claim baseline acceptance, activate an unverified competing pipeline, commit an accepted baseline, publish to main or begin Tasks 2-4 on this evidence. README's replication status remains unchanged. This entry records findings and pending decisions, not new methodological approval.

## Entry convention

For each consequential decision, record the date, decision or proposal, rationale/evidence, alternatives rejected, approval status, relevant commit or reproducible output reference, and remaining concerns. Do not record a proposed change as approved or a planned analysis as completed. Keep sensitive source details in the authorized private research environment.
