# Research decisions

This log distinguishes decisions explicitly made by the research team, verified repository facts, provisional proposals and unresolved methodological issues. It is not a record of completed estimation. Add dated entries as decisions change; retain superseded decisions and their rationale.

## 2026-12-01: Research organization and priorities

**Approved / established**

- Use a paper-specific ChatGPT project for economic reasoning, research design and interpretation; a local Codex/Work project rooted in this repository for acquisition and implementation; and AERA for late-stage writing.
- Maintain the research agenda and approved methodological decisions in this repository. Keep restricted inputs and private research materials in the authorized research environment, not in Git.
- Initial journal target is AJAE. Do not begin submission-oriented prose revisions before addressing the substantive analyses.
- The seven-priority sequence in RESEARCH_PLAN.md is the team's current analysis order. Develop the Monte Carlo design before commissioning its implementation.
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

- Fully synthetic and semi-synthetic Monte Carlo exercises, with oracle recovery before measurement perturbation; a fixed-preference case and a genuine preference-change case. The utility specification, stochastic technology, choice problem, instrument construction, sample calibration and measurement process are still open.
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

## Entry convention

For each consequential decision, record the date, decision or proposal, rationale/evidence, alternatives rejected, approval status, relevant commit or reproducible output reference, and remaining concerns. Do not record a proposed change as approved or a planned analysis as completed. Keep sensitive source details in the authorized private research environment.
