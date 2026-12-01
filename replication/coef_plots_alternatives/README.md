# Alternative files retained during PR #1 reconciliation

This directory preserves the exact versions from `coef_plots` (16aa65b8b30d942b0e844814dc567847f72aacfe) of files also changed on `main` (295d35cc2d3b42e66c6eb5a6a622d0a352c0f3aa). Paths below this directory reproduce their original paths on `coef_plots`. They are archived alternatives, not an approved analysis pipeline.

The reconciliation retains main's versions of conflicting files rather than silently choosing between different fertilizer definitions, weather merges, sample construction and moment estimators. The original main directory layout and legacy cleaning scripts are retained; the 24 moves and 26 deletions on coef_plots are not adopted. Nonconflicting changes to moved files are incorporated at their original main paths. The new plotting/analysis scripts and the branch's updated prod_combined.tex are incorporated at their original names. The existing main version of all_models_mwi.do differs from the branch principally in comments, whitespace and the Stata version header.

The exact original branch versions retained here:

- `ethiopia/eth_append.do` (`c2470808688db6e5c74179a84b74e4ad3549f7d5`)
- `nigeria/nga_append.do` (`8b4d3fd1ac10c34ef3970d02587a658e02833862`)
- `nigeria/wave_1/2010_merge.do` (`fa4242ad73e387ab873e70e1818645ec86e5c9aa`)
- `nigeria/wave_2/2012_merge.do` (`e4c2b53c1ddffb6d2f2b0bb9e298f94559115757`)
- `nigeria/wave_3/2015_merge.do` (`6c3ead9905a01d5ad290cd1358021f2b6126217f`)
- `nigeria/wave_4/2018_merge.do` (`a7b673a66269d870d6de64ea7068b0b7ec65bd51`)
- `replication/all_models_eth_v09.do` (`8b1eebee0b9595a4fb2fd3df08f5c8e9743f3457`)
- `replication/all_models_mwi.do` (`60ecc54dc82fb73fb00cba4b837fe402168fb748`)
- `replication/all_models_nga_v09.do` (`9c57c2e7988d62a7f2dad3c876e18eafb9c20667`)

No Stata analysis or reproduction checks were run in preparing this reconciliation. In particular, the Malawi wave 3 changes include a many-to-many merge and a record exclusion; these require validation. The archived variants and newly added scripts should not be treated as validated estimators or results. Review the merged tree and decide on the canonical analytical pipeline before the next research analysis.
