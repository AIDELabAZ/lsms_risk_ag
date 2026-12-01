# AGENTS.md

## Scope and responsibilities

This repository supports Risk and Rainfall: Specification Sensitivity in Estimating Smallholder Risk Preferences. The initial journal target is AJAE.

- ChatGPT: develop and critically evaluate economic and econometric designs; interpret verified results.
- Work: literature review, institutional research, data discovery and acquisition.
- Codex: implement approved designs, execute analysis, verify results and maintain reproducible code.
- Research team: approve substantive methodological choices, review pull requests and authorize merges.
- AERA: late-stage manuscript editing.

Read README.md, RESEARCH_PLAN.md and DECISIONS.md before substantive work. Treat the checked-out code, verified output and explicitly approved plans as authoritative. Do not assume access to conversations or local files outside the current environment. Distinguish proposals, approved decisions and completed work.

## Repository and data

- Inspect the current branch, working tree, entry points and relevant scripts before editing. Preserve existing user changes.
- Retain the current Stata and R pipeline and country directory structure unless a change is approved. Use Python where appropriate for new data acquisition or simulation; do not rewrite working code merely to change languages.
- Start with projectdo.do, compile-clean_rb.do, the country-specific cleaning and append scripts, and replication/. Verify which scripts actually produced the results; similarly named or archived scripts need not be equivalent.
- Treat replication/coef_plots_alternatives/ as archived competing implementations, not an approved pipeline.
- Resolve paths using the existing configuration or local settings. Do not hard-code new machine-specific paths.
- Keep raw data immutable and restricted microdata, confidential weather records, credentials, private correspondence and nonredistributable inputs outside Git. Check the actual staged files, not only .gitignore. This is a public repository; do not commit private review materials or unreleased sensitive outputs.
- Preserve provenance, source versions, variable definitions and the mapping between data inputs and generated artifacts. Use the authorized local research data folder; report inaccessible inputs rather than manufacturing substitutes.

## Econometric and research integrity

- Implement the approved estimand and design, including sample, units, controls, instruments, fixed effects, moment definitions, standardization, shock timing and inference. Never silently alter these choices.
- Separate exploratory diagnostics from confirmatory analysis. Do not select samples, countries, instruments or specifications on the basis of desired signs or statistical significance.
- Audit identifiers, merge cardinalities, missingness versus genuine zeros, units, panel continuity and extreme observations. Do not use a many-to-many merge as a substitute for establishing keys.
- Establish that the conditional mean and higher central moments are implemented correctly; check residual construction, derivatives, AP/DS scaling and the second-stage estimator against the approved mathematical design.
- For IV work, distinguish relevance, rank and exclusion. Report conditional first-stage diagnostics for the full endogenous regressor vector, not just an omnibus statistic.
- Use common samples and common resamples when comparing specifications where feasible. Record departures, convergence failures and unidentified models. Do not drop failures silently.
- Use reproducible random seeds, versioned dependencies and deterministic output generation where applicable. Account for generated-regressor uncertainty and relevant spatial/panel dependence in approved inference.
- Do not claim a script was run, a result reproduced or an instrument validated unless the corresponding work was actually completed.

## Git and task workflow

1. Identify the approved task in RESEARCH_PLAN.md and review relevant decisions. If design choices are unresolved, propose a plan and obtain approval before implementing them.
2. Synchronize with main and create a task-specific branch, preserving uncommitted user work. Keep changes scoped to that task.
3. Implement and run the smallest meaningful validation first. Run the approved full analysis when its inputs and runtime are available.
4. Record the implementation, files changed, input versions, commands, seeds, tests actually run, output locations, results and limitations. Add consequential decisions to DECISIONS.md; distinguish approved decisions from proposed changes.
5. Prepare a reviewable diff and, when authorized to push, open a pull request. Do not directly push to protected main, bypass protections, merge, force-push, delete branches or perform destructive operations without explicit authorization.

Keep documentation and infrastructure lean. Prefer one clear entry point per analysis and machine-readable intermediate results that support reproducible tables and figures.
