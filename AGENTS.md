# AGENTS.md

## Scope and responsibilities

This repository supports Risk and Rainfall: Specification Sensitivity in Estimating Smallholder Risk Preferences. The initial journal target is AJAE.

- ChatGPT: develop and critically evaluate economic and econometric designs; interpret verified results.
- Work: literature review, institutional research, data discovery and acquisition.
- Codex: implement approved designs, execute analysis, verify results and maintain reproducible code.
- Research team: approve substantive methodological choices, review pull requests and authorize merges.
- AERA: late-stage manuscript editing.

Read README.md, RESEARCH_PLAN.md and DECISIONS.md before substantive work. Treat checked-out code, verified output and explicitly approved plans as authoritative. Do not assume access to conversations or local files outside the current environment. Distinguish proposals, approved decisions and completed work.

## Language and house style (mandatory)

**Write all new data cleaning, analysis, simulation, estimation and visualization code in Stata.** Use Stata's built-in commands, Mata or appropriate Stata packages when necessary. Python is an exception only when the required task cannot be accomplished in Stata. Convenience, familiarity, or a preference for Python is not sufficient justification. Explain the specific limitation and obtain research-team approval before introducing Python or another language. Preserve existing R and other legacy code needed for replication; do not expand its use or port it gratuitously.

Follow the [house style](https://jdavidm.github.io/learn-stata/materials/02-house-style/) exactly when writing or modifying Stata. Read the guide (its [source Markdown](https://github.com/jdavidm/learn-stata/blob/HEAD/materials/02-house-style.md) is also available) and the relevant existing do-files before coding. The guide governs formatting; neighboring files govern project-specific organization and naming. In particular:

- Every do-file begins with the project, creation date/author, edit date/author and Stata version, followed by the existing `* does`, `* assumes` and, where needed, `* to do` blocks. Preserve original authorship and creation dates when editing.
- Use numbered, bookmarked headings (`**# 0 - setup`, `**# 1 - ...`) and decimal subheadings (`**## 1.1 - ...`). Use the guide's full-width asterisk section separators and the surrounding file's established numbering.
- A single `*` introduces concise documentation **before** a code block, explaining its design and purpose rather than its mechanics. Indented `***` comments **after** the code describe important verified results, such as merge counts and observations dropped. Never invent counts or report stale counts as current.
- Use actual tabs: commands start one tab in beneath the documentation; align commands and their objects in columns. Indent loop and conditional bodies one further tab. Break long commands with `///` and use the guide's continuation indentation (three tabs from the outer margin for a top-level command, adjusted for nesting). Do not substitute generic formatter spacing for the house style.
- Use lowercase commands, identifiers and documentation wherever possible, preserving required case in existing variable names, file paths, strings, package names and other case-sensitive content.
- In setup, define paths relative to the centrally configured `$code` and `$data` roots. Open a script-specific log under the existing `$logout` convention using `cap log close` and `log using`; follow the guide's append convention for audit logs. Close the log in the numbered end-matter section, perform necessary export checks and compression before saving datasets, and end with `/* END */`. Avoid duplicate logs or logs in Git.
- Apply the house style to all new and substantively edited code. Preserve existing logical sections, comments and semantics; do not undertake unrelated whole-file formatting changes.

**Approved Python exceptions:** Use the same project/author/date/version preamble (with Python version), purpose and prerequisites, numbered section headings and numbered decimal subheadings, concise preceding documentation and verified result comments. Use Python comments (`#` for documentation, `###` for result comments, numbered headings with `#` separators). Retain the setup-to-end-matter sequence, lowercase snake_case names, one clear entry point, central paths, and a named log. Use four-space indentation for Python syntax (never mix tabs and spaces); use parenthesized continuation and readable alignment rather than Stata's `///`. Do not introduce a package hierarchy, framework or formatter merely to run one script.

## Repository architecture and pushbutton replication

- Inspect the current branch, working tree, master do-file, relevant country/wave scripts, input/output paths and their callers before editing. Understand both the structure within each file and the dependency structure across files. Preserve existing user changes.
- **`projectdo.do` is the sole replication entry point.** Every new production analysis must be reachable from it, directly or through an existing subordinate do-file, in dependency order. Keep the established hierarchy of master files, country/wave cleaning, merging and appending, estimation and visualization. Follow existing filenames, folder placement, global macros, variable conventions and division of responsibilities. Do not build a parallel pipeline, new root driver or reorganized directory tree.
- Extend an existing script in its appropriate section wherever possible. Create a new script only when an existing file cannot accommodate the task coherently; mirror its nearest equivalent and wire it into the existing call chain. Before adding files, justify why existing ones are insufficient.
- Use the existing setup for machine-specific roots and dependency installation. Do not hard-code additional absolute paths. Any approved non-Stata script must be invoked by the Stata workflow with explicit inputs, paths and failure handling; no separate manual command is part of replication.
- With dependencies installed and authorized inputs in their documented locations, running `projectdo.do` must reproduce all current approved analyses, tables and figures without manual intervening steps, editing subordinate scripts or executing scripts individually. Optional stage switches, if needed, belong in the master file. Restricted input acquisition and approved initial configuration are prerequisites, not an excuse for manual analytical steps.
- The current repository is not yet verified to meet this standard. Identify which files produced the manuscript results before activating or replacing legacy calls. Treat `replication/coef_plots_alternatives/` as archived competing implementations, not an approved pipeline. Do not run all similarly named files indiscriminately. Verify actual execution through the master file before claiming pushbutton replication.

## Minimal files and data protection (mandatory)

- Keep the repository exceptionally clean. Do not add files merely for intermediate steps, tests, documentation, convenience, or alternative implementations. No standalone test suites, test fixtures, debug copies, scratch scripts, ad hoc notebooks, extra reports, caches, build artifacts, duplicate datasets or redundant output formats. Do not create new directories, configuration files, packages or tooling unless strictly necessary and approved.
- Use Stata's in-memory operations, `tempfile`, `tempname` and frames where appropriate. Store only necessary reusable datasets, approved results, figures, tables and logs at established locations in the external data/output tree. Do not save every simulation draw or intermediate regression dataset by default. Use reproducible seeds and compact necessary results.
- Validation is required, but temporary test scripts, synthetic fixtures and diagnostic output must be outside the repository where possible. Once validation succeeds, delete every temporary file created for that validation, including temporary scripts and data. Record the commands, checks and outcomes concisely in the task summary or existing log, not a new report. Keep useful correctness assertions in the production code (e.g., `isid`, `assert` and merge checks). If validation is blocked, report the failure and clean up or keep necessary scratch material outside Git; do not claim a pass. Never delete pre-existing user files under the guise of cleanup.
- Keep raw inputs immutable. Keep restricted LSMS microdata, confidential weather records, credentials, private correspondence, nonredistributable inputs and sensitive unpublished outputs outside Git. This is a public repository. Check actual staged and untracked files, not only .gitignore. Preserve input provenance and versions through existing documentation and logs; do not duplicate data or create inventories for every routine operation.
- Before completing a task, inspect the full diff and file status; remove task-generated clutter and ensure that only necessary production code and explicitly approved documentation changes remain. Do not delete or restructure existing tracked files without approval. Use Git history rather than creating backup copies.

## Econometric and research integrity

- Implement the approved estimand and design, including sample, units, controls, instruments, fixed effects, moment definitions, standardization, shock timing and inference. Never silently alter these choices.
- Separate exploratory diagnostics from confirmatory analysis. Do not select samples, countries, instruments or specifications on the basis of desired signs or statistical significance.
- Audit identifiers, merge cardinalities, missingness versus genuine zeros, units, panel continuity and extreme observations. Do not use a many-to-many merge as a substitute for establishing keys.
- Verify conditional mean and higher central moment construction, residuals, derivatives, AP/DS scaling and the second-stage estimator against the approved mathematical design.
- For IV work, distinguish relevance, rank and exclusion. Report conditional first-stage diagnostics for the full endogenous regressor vector, not just an omnibus statistic.
- Use common samples and common resamples when comparing specifications where feasible. Record departures, convergence failures and unidentified models. Do not drop failures silently.
- Use reproducible random seeds, documented dependencies and deterministic output generation where applicable. Account for generated-regressor uncertainty and relevant spatial/panel dependence in approved inference.
- Do not claim a script was run, a result reproduced or an instrument validated unless the corresponding work was actually completed.

## Git and task workflow

1. Identify the approved task in RESEARCH_PLAN.md and review DECISIONS.md. Obtain approval for unresolved methodological choices and any language exception.
2. Follow the sequencing and branch assignments in RESEARCH_PLAN.md. The baseline replication task is explicitly authorized to work directly on local main, without new repository files. Do not publish to protected main or bypass rules without the research team's authorization. No other implementation starts until the accepted baseline is synchronized to remote main. Thereafter create separate task branches from the same accepted main commit, using isolated worktrees and output/log locations; preserve uncommitted user work and keep each task scoped.
3. Implement using the existing script hierarchy and house style. Run the smallest meaningful validation first, then the approved analysis through projectdo.do when inputs and runtime permit.
4. Remove temporary tests, fixtures and diagnostic artifacts. Report files changed, commands, seeds, inputs, checks actually run, results, output locations and limitations concisely. Update DECISIONS.md only for consequential decisions; distinguish approved decisions from proposals.
5. Review the diff and verify no extraneous files are present. When authorized to push, open a pull request. Do not directly push to protected main, bypass protections, merge, force-push, delete branches or perform destructive operations without explicit authorization.
