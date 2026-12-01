# Research plan

## Objective

Assess whether measurement of the agricultural production environment changes the recovery of smallholder risk preferences, rather than merely changing coefficients on weather variables. Distinguish estimator failure, endogeneity, measurement sensitivity and genuine changes in preferences. Initial target: AJAE.

The following priority order was set by the research team on 1 December 2026. Comment numbers refer to the internal manuscript assessment. This file records the agenda, not authorization to implement every proposed methodological choice. Each substantive analysis requires an approved design before coding.

## Preliminary implementation checks

Before the first analysis, identify the scripts and data that generated the current manuscript results. Reproduce a representative baseline where feasible and document the exact input definitions, sample, weather mappings, conditional moment construction, derivative calculations, AP/DS transformations, and bootstrap stages. Reconcile discrepancies before interpreting sensitivity. Do not overhaul the production pipeline as part of this preliminary audit.

## Priority analyses

| Order | Comment | Task | Status |
|---|---|---|---|
| 1 | 8.e | Monte Carlo with known risk preferences | Design to be approved |
| 2 | 9.d | Within-household daily rainfall disagreement | Design to be approved |
| 3 | 8.c | No-IV benchmark | Pending |
| 4 | 8.a | Separate production moment results | Pending |
| 5 | 2 | Estimated changes in preferences after shocks | Pending |
| 6 | 4.a-4.d | Discover and evaluate alternative IVs | Feasibility investigations undertaken; no IV approved |
| 7 | 4.g | Separate sensitivity to rainfall in production and instrumentation | Pending |

### 1. Monte Carlo (8.e)

Purpose: establish whether rainfall mismeasurement can distort recovered AP and downside-risk (DS) parameters when the true preferences are known.

Design a fully synthetic experiment and a semi-synthetic experiment using household-linked rainfall. Specify the utility function or moment-based objective, true preference parameters, profit/production technology, input prices, farmer information sets, endogenous input choices and valid simulated instruments. Establish interior-solution conditions or explicitly model corners. Define the target parameters in the estimator's outcome units.

First verify recovery with correctly measured rainfall and correctly specified technology. Distinguish finite-sample bias, moment-approximation error, weak identification and estimator failure from the effect of rainfall mismeasurement. Introduce controlled measurement discrepancies; calibrate plausible scenarios with the daily rainfall comparison without treating any product as observed truth. Include fixed preferences and, as a separate scenario, genuine post-shock preference changes. Do not choose a DGP to guarantee a sign reversal.

Deliverables: approved mathematical design; reproducible simulation code; bias, RMSE, coverage, sign-error and failure-rate summaries; sensitivity to sample size, identification and measurement scenarios. Record reproducible seeds and retain only necessary results; keep draws in memory or temporary storage unless their permanent retention is approved and essential for replication. A failure to recover the oracle parameters must be investigated before attributing failures to rainfall.

### 2. Rainfall disagreement (9.d)

Construct matched household-location-by-date observations for the six weather products. Verify common dates, units, missing values, household/location identifiers and season definitions; distinguish duplicated exposure at a common location from independent observations.

For each unordered product pair, compute signed daily differences on a consistent ordering, absolute differences and suitable distributional summaries. Retain pairwise sample counts and examine common-support results. Consider a compact pairwise distribution plot, matrix of disagreement measures, and summaries by country, season or rainfall regime; agree the final visualization and weighting before production. Also assess seasonal rainfall correlations and shock classification agreement on matched household-season observations.

Deliverables: documented matching checks, machine-readable disagreement summaries, and publication-quality figures. These are measures of disagreement, not bias relative to true rainfall. Use them to inform, but not uniquely identify, the Monte Carlo measurement process.

### 3. No-IV benchmark (8.c)

Estimate an otherwise comparable conditional-moment and preference-recovery pipeline without instrumenting fertilizer, improved seed, their squared terms or their interaction. Retain the approved fixed effects, weather variables, transformations, sample and inference as far as possible. Report common-sample comparisons with IV results and differences due to sample restrictions separately. Treat this as a diagnostic comparison, not a causal benchmark.

### 4. Production moment functions (8.a)

Report the conditional mean, conditional variance and third central moment estimates separately, together with the input derivatives used in preference recovery. Examine sensitivity across the same weather products and specifications to identify where instability enters. Record sample sizes, identification and fit diagnostics, residual construction and units. Distinguish changes in estimated moments from changes generated by the final preference-recovery stage.

### 5. Post-shock changes in preferences (2)

Recover and report the relevant AP and DS contrasts, not merely the baseline coefficients from models with shock interactions. Verify the estimating equations and parameter transformations in the actual code. For a binary shock with AP = 2 * theta2 and DS = -6 * theta3, the corresponding changes are 2 * delta2 and -6 * delta3. For continuous shocks or repeated exposures, define meaningful contrasts consistent with the approved model.

Produce separate estimates and specification curves for preference levels and changes, with appropriate joint inference. Respect the timing of input choices relative to the shocks and distinguish a changed utility function from changes in wealth, constraints or beliefs.

### 6. Alternative instruments (4.a-4.d)

Review the country feasibility investigations for Ethiopia, Malawi, Nigeria, Tanzania and Uganda; consider other LSMS-ISA countries only where justified. Verify original administrative sources, assignment mechanisms, survey linkage and data access. Apply candidate generation, adversarial screening and empirical verification. Do not use instrument availability, first-stage strength or favorable estimates as a substitute for exclusion.

Evaluate direct effects on the first three conditional moments, input quality/composition, timing, complementary services, local prices and other production decisions. Establish independent identifying variation and conditional first-stage strength for fertilizer, seed, their squares and their interaction. Assess sample support and the relevant level of independent assignment and inference. Country choice must follow defensible measurement, identification and panel support criteria, not significance of weather or preference coefficients.

Deliverables: source inventory, construction plan, linkage and first-stage diagnostics, exclusion assessment, rejected candidates and a recommendation for research-team approval. Do not request restricted data or contact custodians without authorization.

### 7. Production versus IV rainfall sensitivity (4.g)

Implement a crossed comparison:

| Production rainfall | IV rainfall fixed | IV rainfall varied |
|---|---|---|
| Fixed | Benchmark | Instrument sensitivity |
| Varied | Production sensitivity | Joint sensitivity |

Define the reference product and specification grid in advance; hold the nonweather instrument set, shock measure and comparison sample fixed where possible. Match the same underlying households and seasons across products. Report identification failures and differences in the moment functions as well as AP/DS. Consider an additional diagnostic excluding rainfall from the instruments if the remaining instruments identify the model. Reference-product choice must not be based on favorable results.

## Dependencies and remaining review

Develop items 1 and 2 in parallel at the design stage; the rainfall disagreement evidence can inform simulation calibration. Complete the baseline checks before interpreting any new estimates. Country data acquisition can continue in parallel with design, but adoption of an IV is a separate research decision.

The initial seven tasks do not exhaust the manuscript assessment. Remaining work includes data harmonization and support, the economic model and interpretation of preferences, inference, economic significance, specification sensitivity, and manuscript revision. Record new priorities only after discussion with the research team.

## Completion standard

Implement all approved analyses in Stata following AGENTS.md, using the established script hierarchy and calling them through projectdo.do. Use another language only when the task cannot be accomplished in Stata and the research team explicitly approves an exception. Extend existing scripts rather than creating standalone pipelines. Before considering the analysis complete, verify the actual run through the master do-file wherever authorized data and the runtime are available.

Retain the approved design, exact input/commit references, essential outputs and reproducible seeds. Use existing logs, task summaries and DECISIONS.md for verification results, limitations and consequential decisions. Do not create separate documentation, test suites, debug copies or intermediate datasets merely to satisfy deliverables. Delete temporary tests and their artifacts after validation; report any blocked checks. A task is complete only when its required outputs and checks have actually been produced and reviewed.
