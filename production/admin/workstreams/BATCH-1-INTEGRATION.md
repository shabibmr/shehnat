# Batch 1 integration candidate — 2026-12-11

Base main: 2634354bebcc75eeb52f6239a7c668ce5168e808

Parents (preserved original workstreams):
- kyc: 3089d240c83b9f653a074db4be398025b31ac9d8
- iam: de0930a67feca8fc021e4a49b8216b2e851b3a82
- review-queue: 35f9f9d97314f246cd52ba4dea017d4a78d579dd
- deal-broker: 87cc39f56b9462950fbe4e69683302724a54d1a7
- audit-notifications: aa45efe8dfe84faa84b61e1043cda85ec191ed4a

All 58 unique workstream paths included. The three differing shared files app.ts, App.tsx and Layout.tsx are reconciled; shared design acceptance document is byte-identical. The integrated candidate adds a bounded, transactional staff assignment notification using existing approval actions and notifications; no external dispatch, raw template, or sensitive payload projection. The combined contract inventory and assignment notice regression are authored, not executed.

PR #79 at f6a6edf6: open, mergeable=false and nine failed prior workflows; preserve separate ADM-010/011/012 work, do not import its unverified backend changes or generated types. Coordinate additive Batch 1 routes during final reconciliation; exact generated declaration required from actual generator. PR #72 at af341ae7: open; existing recipient-scoped delivered in-app/read_at contract compatible by source inspection with 086; actual combined migration/CI not proven. No duplicate table or index. Merged PR #66 already in base.

Staff provisioning remains verified Firebase/operator-only. No unverified identity binding added. Initial exposure approval history, full audit export policy, lifecycle/assignment concurrency and actual browser/financial/DB acceptance remain outstanding. Existing bounded export preserved. No task completion claimed. No live migrations, Firebase changes, deployment or financial gate changes. No canonical tracker updates until accepted. All original branch heads left untouched.

## Follow-up implementation — 2026-12-11

- ADM-049: history includes actual scoped manager.approved records (024/041/044) alongside amendments. Unknown historical source, reason and profile version stay null; no invented initial limit. Reactivation checks active registration country. Exact cents preserved; updated regressions authored.
- ADM-087: new owner-only complete metadata export for an explicit UTC interval of at most 31 days and 1,000 rows. Rejects oversized results instead of truncating, requires reason, appends an export audit event in the same transaction, responds after commit. JSON only; these conservative bounds are a candidate policy pending acceptance, not a legal retention/export policy. Existing search pagination preserved.
- ADM-075: atomic named provisioning added to the existing separately authorized operator command and CLI, with audited name and role. No HTTP grant or arbitrary browser identity binding. Verified Firebase issuer/UID/email remain operator responsibilities. New staff invitation UI is not implemented; it requires an approved identity-proof enrollment flow.
- All new tests authored, not executed. Initial integrated workflow 48837111398 still queued with no declaration artifact; PR #79 and #72 unchanged and separate. Preserve schema drift, staging UAT and financial gates. No live migration applied; candidate migrations 074/076/085 updated in repository only.

## Exact generated contract recovery — 2026-12-11

- Latest pre-generation candidate a16a004c214cbd11a0a9c52eab42864150199a38, workflow 48838280717 job 150170897638: `gen:api` and `gen:api:check` succeeded. Downloaded actual unexpired artifact 16558891538 (admin-api-declarations), whose schema.d.ts is 391069 bytes, SHA-256 853cdbba31460e33a6f809be1819b452401aca52e4a8a220332c93b83c36ebf4 and Git blob abd45118522eba8038b10b3e97637c369814e97e. Repository blob verified identical to artifact; no hand-authored declarations or weakened drift check. All 12 new staff paths included, existing paths unchanged. Prior integration workflow 48837111398 failed mandatory checked-in declarations; fresh verification still required. Existing ADM-010 scope in PR #79 remains separate. No full engineering or staging acceptance claimed.

## CI defect correction — 2026-12-12

- Workflow 48852407455 job 150221085262 passed backend build, generation, generation check, artifact upload and mandatory checked-in declaration verification; failed application typecheck. Workflow 48852407339 job 150221084453 reproduced StaffDirectoryPage.tsx line 33 extra JSX brace. Both failed before unit tests/build; fixed exact syntax.
- Workflow 48852407419 jobs 150221085322 and 150221085957 failed migration 076 during disposable database setup, before smoke/browser tests. Root cause was malformed string replacement expansion of `$'` in SQL regex, duplicating trailing migration sections. Restored complete scoped approval/amendment union, exact positive integer filter and cursor, removed duplicate trailing blocks, preserved country eligibility check and all security/financial controls. Verified one transaction and four function definitions by source inspection, not PostgreSQL execution.
- Adopted generated Batch 1 response/request types in approvalQueue, staffIdentity, dealBrokers and auditInbox without replacing unknown-response runtime validation with casts. Schema artifact unchanged. Full typecheck and acceptance still outstanding. Previous backend/database/security/adapter/Investor jobs at a16a004c were cancelled; cannot count them as passes. No new feature scope, deployment, live migrations, Firebase changes or gate activation.


## Consolidated implementation checkpoint — 2026-12-12

This checkpoint supersedes the earlier instruction to keep PR #79 source separate and defer all canonical tracker edits. The project owner now explicitly requested source reconciliation and a central batch register on this integration branch, not completion or merge.

- PR #79: source schemas and shared support-reference handling reconciled into Batch 1 (12c5367–e587367). Preserved Batch 1 routes, session isolation, financial guards and exact producer assertions. 94-operation candidate inventory (82 staff + 3 common + 9 shared) remains unexecuted.
- Generated client adoption for overrun, sales, proceeds, settings and listing detail (89bda3e, 01bd0ee, 7479e65, e40092c). Exact combined declarations are stale until regeneration; do not count compilation or schema acceptance.
- Notification sidebar count/cache, assignment refresh, review-queue navigation and recipient isolation/browser regressions (8508727–ab25ab1). PR #72 remains separate; migration 071/086 fresh and upgrade compatibility has not been executed.
- Session expiry and permission changes now invalidate the API session epoch and supersede stale refresh generations (1b3bbc4). Dev-token sign-in explicitly restricted to dev mode. Existing same-review draft retention on expiry preserved. Runtime and race acceptance remain open.
- Canonical Admin TASKS.md updated in 01803c3: all 102 IDs and 47 historical completion checkboxes retained; 13 Batch 1 and 14 Batch 2 allocations, dependencies and separate acceptance phases recorded. Four planned Batch 2 branches remain untouched.
- No test execution, workflow dispatch, PR merge, live migration, deployment, Firebase change or financial gate activation in this implementation-only iteration.

Remaining before combined acceptance: synchronize main; regenerate exact declarations from the actual consolidated backend with locked dependencies; finish static review and browser/SQL fixture preparation; coordinate PR #72 and reconcile PR #79 overlap before integration. Owner enrollment policy, Broker commitment lifecycle, export bounds, additional event templates, authoritative visual reference and staging UAT remain explicitly unresolved. See [Admin TASKS.md](../TASKS.md) for the consolidated register.

## Hosted CI acceptance restart — 2026-12-12
- Synchronize with main f79db67d, including accepted PR #83, merged backend tracker PR #71 and Investor notification PR #72 merged independently during this review. Preserve both notification route registrations and separate migration 071/086 functions. Restore real PostgreSQL 18/browser acceptance and the separate synthetic Chromium suite for this candidate. Keep the mandatory checked-in declaration byte comparison, all existing tests and hosted runner concurrency/permissions. Run expanded backend contract tests before the declaration diff, with the exact generated artifact uploaded first. No assertion weakening or gate changes. Prior self-hosted generation 48918279848 was interrupted by runner shutdown; no usable artifact. Fresh combined engineering acceptance required, not claimed.

## Exact combined API generation — 2026-12-12
- Hosted contract run 48920997308, job 150459898892 at df961fae: actual generator and repeat generation check passed; artifact 16593750141 recovered. Offline contract and serializer tests 19/19 passed, 82/82 staff plus 3 common and 9 shared = 94/94 audited success operations. Mandatory drift check correctly failed against previous checked-in declarations. Admin build 48920997192 failed typecheck with missing success response types and cascading implicit-any diagnostics; no evidence of a separate type defect yet.
- Verified artifact ZIP SHA-256 b8d030a5fa469b72d63bd03ddca73c25aeac33b4bdeacdd5a166847d4b4504cf against Actions metadata. Exact extracted declaration: 566635 bytes, SHA-256 7ef799a7b51afce636ac9173208b9fa60813a7a8f7bcf3c8f7a841ac6b9d4faf, Git blob 603f34c86908c3576bc0f550bcdc8e80dc36bf30. Applied all 166 hunks of the actual CI generator diff to the previously tracked blob, verified every context line and identical Git blob hash to the extracted artifact before committing. No handwritten declaration or drift-check exception. Fresh exact-head acceptance remains required.

## Hosted acceptance correction — 2026-12-12
- Exact head eea95fd2: eight of nine workflows passed. Admin 48921299436 job 150460896570: strict typecheck, 87/87 Vitest tests (22 files), production build, 4/4 synthetic Chromium tests, lockfiles unchanged. API 48921299569 job 150460896767: generation, repeat check, artifact, mandatory tracked declaration diff, 94/94 audited operations, 19/19 contract tests, typecheck all passed. PG17 database 48921299438 and restricted backend 48921299369 (69/69, no skips), PG18 validation job 150460981919 (69/69, no skips), security 48921299395, financial 48921299367, adapters 48921299378, Investor 48921299355 passed.
- Real browser run 48921299364 job 150460981635: 16/17 passed. Staff assignment inbox test reached the Notifications page after successful recipient ownership, foreign read denial (404) and investor denial (403) assertions, then timed out at exact label Show. Source inspection identified an implicitly wrapped select whose option text can contaminate label matching. Give it an explicit separate label and associated id; use an exact accessible combobox locator and assert visible/enabled and initial/selected values. Preserve every prior read durability, recipient isolation, authorization and session-switch assertion. Fresh full browser acceptance still required; do not classify as passed. No live changes or policy/gate changes.
