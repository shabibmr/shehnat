# A10 retained-code evidence — Groups 08–10

Checkpoint 2026-12-15 IST. Main 0be2f5ab36c241908fae6ffb8e8f771539ead5d6. Original Group 15 / Cycle 25G remains open. Historical #146 is unchanged. Canonical tracker imported unchanged from #147 feb102c03afec6afd378d891509e0ac74c175e06, blob 667c928dfef9fe1296f2b5248d40a313a4375854; B01 must reconcile the duplicate planning path at integration.

## Actual source dispositions
| Requirement | Path / evidence | Disposition and owner |
|---|---|---|
| IBD-10/12, Group 08 | production/backend/src/investor-read.ts main b7e400159a06763b2ea6e01a0c8369d4b26c08eb; #151 3d27888f7411e0a479af081db49abacb435630db blob b52615f373059535a576dd38c5491c0bf80c1707 | Candidate validates UUIDs, integer cents/bigint bounds, timestamps and projection shape; active A04 recovery, not accepted. Verify migration 211 receipt-backed zero allocation, actual actor isolation, full-account aggregate and consumer tests. |
| IBD-24, Group 08 | production/backend/src/a07-wallet-statement.ts #158 c391409e8f5746071ccc97322be1d0e2dd7ecfdb blob e5bd5a2dd4f0a5d3de9de092ac8d103da0690d15 | Internal serializer checks ordered UUIDs, page snapshot, totals, journal count, balance conservation and SHA256 identity. A07 active recovery; actor-scoped producer and HTTP authorization not established. Coordinate A03/A04/A07/B01; do not expose internal serializer as an authorization boundary. |
| BE-23-R1/R2, IBD-29/30, Group 09 | production/backend/src/outbox-loop.ts historical feat/be-23-background-worker a9eed8fae78fbc60e36d3472a4828b1ffd05b694 and main identical blob 76401716290b2fefbd6fcf353d9d3252e0e96234; #155 c26ccd5b839f035082c95c16c00295b0d58ee255 blob fd91a2d2805dcb15730f701e1f8265b4f68b2aa6 | Historical source recovered exactly; candidate adds cancellation, malformed claim/outcome checks and failure backoff. A06 owner; historical tests and actual restricted worker acceptance still open. |
| IBD-M5, BE-28-R2, Group 10 | production/backend/src/readiness-probe.ts main 0491a288f6fd1923efb4fe5e33c404341e64f077; #159 1dc84369b7a0cde37b74d353040691310eda9ac2 blob 59c8a02343f25278dc9917046e1099898aad6636 | A09 addresses mutable options, shared deadline and late-success caching. Keep candidate with owner; verify regression and integrated CI. Not operational readiness. |

## Write-set review
All 25 observed open PR filename lists retrieved in batches: 160,159,158,156,155,154,153,152,151,150,149,148,147,146,144,143,142,139,135,132,126,124,122,121,118. No A10 evidence-path overlap; #147 alone contains original A10.md planning copy. No domain source edits authorized by this register. B01 owns shared paths. Prior #146 and B01 inventories retained; no fresh exhaustive branch inventory claimed.

## Outstanding
All 35 IBD rows still require individual dispositions; retained tests, remaining divergent branches, cross-application contracts, worker supervision, backup/restore, bootstrap mismatch, provider/legal policy, performance and staging UAT remain open. No new code recovery or test execution claimed by this checkpoint. Preserve original 32 parents, 25 residuals, 19 policy items and all canonical identifiers. No merge, deployment, live DDL, staging writes or financial/provider activation. Next: compare exact historical test bodies and candidate assertions; coordinate concrete gaps to owner PRs; implement independent A10 tooling/tests where justified.
