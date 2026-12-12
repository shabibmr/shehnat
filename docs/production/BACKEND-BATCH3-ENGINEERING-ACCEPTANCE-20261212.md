# Backend Batch 3 — engineering acceptance and owner-decision manifest

Date: 2026-12-12. PR #90, integration/backend. Accepted engineering revision: b34c8bfde6a82e709ae6a2a3c72160fdfc31a189. Main: 17871646beae8041da10d0013600eb769c9e4dbb. Draft; not merge or release authorization. This manifest records observed checks, not acceptance of unspecified policy. All 25 residual requirements remain open.

## Exact engineering evidence

All eleven workflows passed at the accepted revision:
| Workflow | Run |
|---|---|
| Backend PG17 | 48954472400 |
| PG18 integration | 48954472421 |
| Database validation | 48954472467 |
| Dependency reproducibility | 48954472427 |
| API generation and exact drift | 48954472418 |
| Dependency evidence | 48954472451 |
| Admin build | 48954472360 |
| Investor validation | 48954472433 |
| Financial reference calculator | 48954472439 |
| Backend adapters | 48954472373 |
| Staging security | 48954472477 |

PG17 job 150569096339 and PG18 job 150569097063 each 209/209 tests passed, zero skipped/failed, including inbox projection and disposable alert transition regressions. Database 12/12 jobs including Batch 3 PG17/18 upgrade jobs 150569096835/150569096911. Dependency reproducibility 3/3 jobs. Contracts job 150569096249 19/19 with exact tracked declaration drift check; dependency-evidence job 150569096578 20/20. Browser-policy job 150569096889 passed; browser, investor-browser and admin-browser jobs 150569155633/150569156063/150569156174 deferred, not accepted. No manual rerun.

Report timings PG17/18: maximum 366-day window 4.341/4.160 ms, 20 repeated populated SQL calls 10.467/8.077 ms, 20 concurrent restricted HTTP requests 59/60 ms. Actual disposable fixture timings, not production workload certification.

Artifact 16608870349 verified archive SHA256 11fbc220da7548714fd267b71c75b82dc760d5429645e0f6cc4294adfdda7181; tracker retrieved 2026-12-12T08:52:00Z SHA256 3a03839a83b0be6debb323b0f3af56d2ac9478c6f9ec4ec53c7255c0aeb6488a. Production image sha256:1f7d80dc3be334a164057498ba2ce51a8c0ee71c7b3eaadb9e6b6c8021cd81fd; staging sha256:e79464eff78b30e1784eccca9d0bdd83dfd262c7f19960ff71bde163fc3f7420. Direct archive comparison to artifact 16607139577 verifies exact 13 previously fixable source/advisory keys removed in each image, zero added, five fixed source floors intact, zero installed-before-fix records. Production 115 open + 1 undetermined, 75 urgency unassigned/unknown, 40 unimportant, 1 low; 16 sources without tracker entry. Staging 229 open + 3 undetermined, 167 unassigned/unknown, 64 unimportant, 1 low; 20 sources without tracker entry. No high/critical assigned urgency is not proof of safety. No waiver or production certification.

## Seven residuals — engineering versus dependency

| ID | Verified engineering scope | Remaining dependency |
|---|---|---|
| BE-23-R1 | Existing in-app registration/listing/financial/shipment/expense/withdrawal/refund/amendment/delay producers; outbox dedupe, retries, lease recovery, rollback and concurrency; owned inbox privacy/read marker | Owner-approved event/recipient catalogue for additional producers; exact release acceptance |
| BE-24-R1 | Amendment-aware reports, historical/current distinction, actual restricted processor and requester HTTP lifecycle, exact API contract | Owner acceptance of implemented report scope; no additional report types specified |
| BE-24-R2 | Bounded disposable scheduler and synthetic sequential/concurrent report timing | Approved retention, storage/quota, recurring scheduling and representative workload targets |
| BE-27-R1 | Installed npm content/executables, repeatable clean install, actual OS inventory, Debian assessments and 13 fixes | Deployment-specific exposure triage, signed provenance and immutable package resolution; supply-chain/action modernization separate |
| BE-28-R1 | Aggregate restricted queue backlog, age, dead-letter, leased/delayed/exhausted counts, exact metric rendering and login acceptance | Representative backlog data and acceptance targets |
| BE-28-R2 | Restricted single-session worker, failure budget, required-family health, shutdown, local metric output and opt-in alert transitions | Production runtime, telemetry transport, thresholds, on-call ownership and operational acceptance |
| BE-CS-R2 | Immutable assigned-reviewer comments for identity-KYC and manager registration, audit, participant notice, pagination/replay, race/foreign/revoked access acceptance | Broader subject/access policy and redaction/retention; initial onboarding scope CS-04/10 implemented |

No new implementation gap with an approved specification was identified in this pass. No further equivalent tests, scope expansion or speculative package upgrade. Engineering acceptance is scoped; not full residual completion.

## Owner decision register — proposals only

D1 — Notification scope (BE-23-R1). Accept existing 38 fixed template codes (34 historical plus four in-app-only) as current engineering baseline, or specify additional required events individually: exact committed transition, recipient role/relationship, in-app vs other channel, recipient eligibility at dispatch, minimal allowed message fields, dedupe scope. Candidates for explicit review: listing returned/rejected/terms acceptance; amendment proposed/rejected/cancelled, financial amendment approval; operational takeover; non-delay incidents; payment/settlement/recovery. These are review candidates, not asserted approved or missing producers. No sensitive reasons/evidence or external delivery without separate consent/provider approval (BE-23-R2). See CS-11/13 and notification-templates.ts; in-app template count alone is not proof every producer/recipient is accepted.

D2 — Report retention/scheduling (BE-24-R2). Specify separate duration for generated CSV data, job receipts/audit history and failed/cancelled jobs; legal hold, authorized deletion/anonymization, storage destination/encryption, requester/global quota and whether recurring reports are allowed (frequency, timezone, recipient, scope). Suggested discussion defaults, not approved: 30-day export payload retention, retain audit/receipt according to legal policy, manual exports only until approved scheduling, no automatic deletion. Existing caps 1000 rows, 1 MiB JSON, 10 lifetime jobs/requester and 1000 global jobs are conservative development bounds, not final production policy.

D3 — Workload (BE-24-R2/BE-28-R1). Provide expected listing, shipment, step, expense, amendment, incident, export job and outbox counts (including historical/dead backlog), concurrency/arrival rate, test hardware and acceptable p95/p99 latency, timeout and resource limits. Suggested starting synthetic profile for approval only: 10,000 listings, 30,000 shipments, 150,000 steps, 100,000 outbox rows, 20 concurrent staff readers; p95 <= 500 ms for operations report and <= 250 ms for queue sample on agreed hardware, no timeouts or incorrect totals. Adjust to representative production expectations; no production data extraction assumed.

D4 — Production monitoring/supervision (BE-28-R2/BE-23-R2). Decide runtime host/orchestrator, separately restricted identity, replica count, health/scrape interval and private destination, alert recipient/transport, on-call escalation, per-family backlog/age/dead thresholds, retry/backoff and restart limits, incident runbook and operator approvals. Existing disposable settings require all four explicit values, no defaults. Suggested review values: sample every 30 s, freshness 60 s, backlog > 100, oldest > 300 s, dead > 0, with alert escalation owner and recovery semantics. Do not apply or activate these suggestions. External providers and financial policy remain separate.

D5 — Migration 139 coordination (merge blocker, BE-26-R2). PR #90 139_outbox_queue_health.sql Git blob f5eedc5f312ff5fe1d5e82c7f5c13f627fb7c907; PR #89 head ff21f5792e9f76b4f8d41bc8093e5af160a7386b 139_investor_core_read_models.sql blob 23806ccac834af9b310c755b3d6e06d869638ec2. Both branches remain open and unmerged; PR state is not applied-history proof. Operator must supply read-only applied inventory for every managed database/cluster/environment: full filenames, checksums, deployment revision, environment identity and verification date, plus reconcile actual schema with deployment records. Use database/README.md, migration_history_evidence.py and check-migration-identities.sh. Historical staging evidence through 039 is insufficient to certify all environments now. If either file is applied, preserve its exact identity. If both provably unapplied, centrally reserve a unique prefix for one candidate and coordinate merge order after owner authorization. Suggested ordering: keep backend 139–142 intact and consider next unused prefix for Investor only if verified unapplied, checked against all reservations and separately authorized on #89. This is a proposal; do not modify #89 or renumber either in #90. If evidence conflicts/missing, halt. Never mark by prefix alone, rename/replay applied migrations or assume applied history from source.

D6 — Security/provenance (BE-27-R1). Assign release security reviewer, triage actual deployment exposure of 116/232 remaining source/advisory records and absent tracker coverage, decide required attestation/signing/verification and immutable package-resolution policy. No blanket waiver. D7 — Staff comment scope (BE-CS-R2). Confirm current assigned onboarding review scope sufficient for this engineering merge; define broader subject/role/revision matrix and redaction, retention/legal-hold policy separately. No unsupported investor-registration or KYC-renewal policy added.

## Merge and release conditions

1. Owner explicitly accepts completed engineering scope while carrying the specified residuals; no residual IDs removed. 
2. Resolve 139 conflict with verified history and unique reservations; recheck synchronization and actual migration upgrade acceptance after any authorized change.
3. Verify exact candidate engineering workflows (including mandatory generated API drift) and unchanged or approved code/migration identity. If documentation commit triggers checks, inspect them; no unnecessary dispatch or reruns.
4. Keep draft until merge conditions met. Browser acceptance under authorized 10-PR batching remains deferred, mandatory before release; staging UAT and exact-release security/financial gates remain mandatory. No launch approval.
5. No deployments, live migrations, provider/worker activation or financial activation. Original branches preserved.

Evidence references: TASKS.md; docs/production/BACKEND-BATCH3-ITERATION7-20261212.md; common-services/FUNCTIONAL.md CS-04/08/10/11/12/13; BE-24-EXPORT-JOBS.md; BE-24-ITERATION-9.md; BE-28-WORKER-HEALTH.md; specifications/onboarding/FUNCTIONAL.md; database/README.md. All 113 existing migration files and exact API declaration preserved. This is documentation-only reconciliation at an engineering-green revision.
