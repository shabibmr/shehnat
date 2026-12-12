# Deal Broker release acceptance matrix

All entries below are pending until evidenced against the integrated commit.
Use synthetic identities A and B, isolated staging storage, approved test
configuration, and a disposable database. Never run financial write tests
against production. Do not publish tokens, real documents, bank details or
full API response bodies in logs.

| Task | Required evidence |
|---|---|
| DBR-100 | All feature domain/BLoC tests; stale request races; exact minor-unit calculations; passing test report |
| DBR-101 | 360/400/840/1440 logical widths; loading/error/empty states; complete forms; no layout overflow |
| DBR-102 | Register → KYC → independent Admin approval → listing draft → review → funding → execution → expense → sale/receipt → settlement (when enabled) |
| DBR-103 | Token expiry, logout, revoked lease, account switch, stale requests, direct links, HTTPS and no cross-origin redirect |
| DBR-104 | Actor B cannot read/write actor A listing, shipment, evidence, wallet, receipt or withdrawal; denied requests leave state unchanged |
| DBR-105 | Concurrent same-key retry yields one journal/request; changed payload rejected; different keys cannot overspend; reconcile exact cents and holds |
| DBR-106 | English/Arabic complete translation, RTL, large text, focus traversal, screen reader, contrast and touch targets on real devices |
| DBR-107 | Isolated staging project, migration history, HTTPS, restricted runtime roles, scanner/storage, synthetic accounts and health check |
| DBR-108 | macOS simulator build, physical iOS device test, approved signing and TestFlight evidence |
| DBR-109 | Android debug build, physical device test, approved release signing and internal distribution |
| DBR-110 | Independent Broker/Admin/Investor end-to-end UAT and owner sign-off |
| DBR-111 | Approved release commit, rollback rehearsal, operational alerts, support contacts, handover and explicit release authorization |

## Negative integration cases (not executed)

- Unauthenticated protected endpoints reject access; expired/revoked identity
  cannot recover old results. Staff-only endpoints reject customer tokens.
- Two unrelated brokers exercise known owned IDs across listing and shipment
  detail, funding, sales, expenses, documents, withdrawal and settlement.
  A random missing ID alone does not prove ownership isolation.
- Incomplete KYC, returned and rejected applications, blocked countries,
  restricted accounts and stale listing revisions fail closed.
- Deposit, expense, receipt, proceeds and withdrawal: timeout after server
  commit, original-key replay, changed-payload conflict, concurrent requests,
  insufficient funds and rejected financial gates.
- Confirmed journal entries conserve money; holds are not deducted twice;
  approval is not external payment. Test rollback on partial failure.
- Missing/wrong-owner/wrong-type/quarantined evidence cannot satisfy a required
  document. No public storage URLs or raw credentials.
- Settlement readiness is diagnostic only until approved rule and posting
  contracts exist. No synthetic distribution may be described as posted.

## Local verification

Run from production/deal_broker:
```sh
bash scripts/verify-release.sh web
bash scripts/verify-release.sh android
# macOS only
bash scripts/verify-release.sh ios
```

Existing CI remains the integration authority. Record commit SHA, toolchain,
test totals, workflow run URL, target build and failure logs after sanitizing.
A debug APK or unsigned simulator build does not establish release readiness.

## Release stop conditions

Stop for any failed security or financial test, missing approved financial
rule, missing signing or provider credentials, unverified migrations,
unresolved P0/P1 defect, incomplete cross-role UAT, or absent owner approval.
No gate activation or deployment is performed by this branch.

## Consolidated local evidence (after integration)

Run once on the integrated commit: `bash scripts/verify-release.sh all --disposable-db`.
Docker PostgreSQL 17 is created on a random loopback port and removed on exit.
No supplied database URL is used. Node 24+, Flutter 3.50.2 stable, Python 3,
Android SDK/JDK, macOS/Xcode, Docker and psql required. Without Docker use
`all --backend` for non-database tests only. Do not accept skipped DB tests.
The runner preserves private logs, commit SHA, worktree status, step exit
codes, Flutter JSON counts and coverage. A dirty worktree is not release evidence.
No raw logs, coverage or credentials should be committed.

| TST | Implementation/evidence | Status |
|---|---|---|
| 01 | Unified runner and target selection | Authored |
| 02 | CI-pinned Flutter check and Node minimum | Authored |
| 03 | Enforced lockfile and diff | Authored |
| 04 | Flutter analyze | Authored |
| 05 | All Flutter tests | Authored |
| 06 | Access BLoC failure regression; feature BLoCs after integration | Partial |
| 07 | Coverage and JSON count report, reject skipped/incomplete | Authored |
| 08 | Foundation widgets; integrated forms pending | Partial |
| 09 | 360/400/840/1440 existing tests | Partial |
| 10 | Access failure/locked tests; feature states pending | Partial |
| 11 | Existing backend suites and API status regressions | Partial |
| 12 | Existing restricted onboarding tests; full app journey pending | Partial |
| 13 | Existing funding/listing tests; full app journey pending | Partial |
| 14 | Existing sales/proceeds/expense/race tests; full app journey pending | Partial |
| 15 | Existing signed JWT tests and local revoked lease | Partial |
| 16 | Existing revoke/401 plus invalidated pending response | Partial |
| 17 | Existing delayed identity test; real account switching pending | Partial |
| 18 | Restricted backend tests; full two-broker matrix pending | Partial |
| 19 | Existing protected initial link test; integrated routes pending | Partial |
| 20 | Existing scanner/evidence tests; device preview pending | Partial |
| 21 | Existing database smoke and finance tests | Partial |
| 22 | Existing multi-session race scripts; app concurrency pending | Partial |
| 23 | Existing feature retry tests after integration; actual interrupted response pending | Partial |
| 24 | Native encrypted storage and cross-process/device verification pending | Blocked |
| 25 | Existing RTL tests; complete translations pending | Partial |
| 26 | Real-device accessibility and large text pending | Partial |
| 27 | Benchmark protocol, no baseline measurements | Partial |
| 28 | Benchmark protocol, no latency measurements | Partial |
| 29 | Benchmark protocol, no memory measurements | Partial |
| 30 | Isolated database runner; actual staging deployment pending | Partial |
| 31 | Existing synthetic fixtures and fresh container | Partial |
| 32 | Web build command; actual result pending | Authored |
| 33 | Debug Android build command; signing/device pending | Partial |
| 34 | Unsigned iOS simulator build; signing/device pending | Partial |
| 35 | Cross-role UAT checklist | Partial |
| 36 | Release/rollback runbook; rehearsal pending | Partial |
| 37 | Monitoring/handover requirements; operational setup pending | Partial |
| 38 | Private evidence report; acceptance sign-off pending | Partial |

All statuses are authoring checkpoints, not acceptance. Record actual result,
commit SHA, run date, reviewer, evidence location and remaining blocker for
every DBR/TST before checking original tasks.
