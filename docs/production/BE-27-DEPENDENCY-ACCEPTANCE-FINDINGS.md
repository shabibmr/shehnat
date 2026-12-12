# Batch 2 dependency acceptance findings

PR #88 head 5fb5f831941ae5ab27020513e8f9c4893f02fda0: 9 of 10 PR workflows passed. Dependency evidence run 48941980203 / job 150528873124: lockfile inventory and SBOM graph passed; actual registry audit failed (3 moderate, 1 high, zero critical; 4 total); immutable-reference check failed on mutable action and container tags. Previous audit output only contained severity counts, insufficient to select exact fixes. No vulnerability waiver.

Pinned 60 existing action references to the exact upstream commit resolved from each existing major tag by GitHub's public commit API (all five returned verified=true). No workflow trigger, job assertion or deployment authorization changed by pinning. Upstream resolved identities:
- actions/checkout@v4 → 11d5960a326750d5838078e36cf38b85af677262
- actions/setup-node@v4 → 49933ea5288caeca8642d1e84afbd3f7d6820020
- actions/upload-artifact@v4 → ea165f8d65b6e75b540449e92b4886f43607fa02
- actions/setup-java@v4 → cf277c60eb25467037889841efdb72551f06f6c3
- subosito/flutter-action@v2 → 1a449444c387b1966244ae4d4f8c696479add0b2

The new audit summary includes sanitized package identities, advisory IDs/URLs and available fixes; any advisory still fails the check. Read-only official registry manifest inspection added to dependency evidence job. The current environment could not retrieve official container digest metadata directly, so no digest guessed and no image changed. Next exact-head results must establish registry digests, actual advisory/package remediation, and acceptance. Do not merge while the dependency evidence gate fails; do not deploy or activate financial functionality. Historical Batch 1 residual scope, browser consolidation and staging UAT remain mandatory.
