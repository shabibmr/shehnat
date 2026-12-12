# Group 01 — ENG-03/04/06 contract and regression checkpoint

**Baseline:** `51496682a3fac9f118845a11a6b0da6561d90e9e` (documentation-only successor to tested code `f761cef1`).  
**Status:** static review and corrective implementation; tests authored, not executed. No backend response schema or generated declarations changed. No new CI or deployment.

## ENG-03: six concrete contract gaps

Reviewed all 21 Admin API source modules (including client/reference/helpers) and direct review/history call sites inspected during this checkpoint. Existing dynamic staff-route inventory discovers every registered staff path; its previously accepted staff/common/shared scope remains unchanged and still requires zero unexplained missing contracts. The explicitly enumerated shared Admin inventory contained only nine operations. Six additional registered shared operations used by the Admin have request schemas where applicable but no explicit 2xx response schema:

| Method/path | Admin caller | Backend producer and effective SQL | Required contract correction |
| --- | --- | --- | --- |
| GET /api/v1/shipments/{id}/execution | operations.ts | shipment-execution.ts; migration 065 replaces shipment_execution_read | Preserve full effective projection, original fields used by other clients, exact nullable assignments, effective Step fields, history and schedule. |
| POST /api/v1/shipments/{id}/execution | operations.ts | shipment-execution.ts; migration 065 shipment_execute | Shipment ID, next execution version, nullable derived stage, exact status/error semantics. |
| GET /api/v1/shipments/{id}/amendments | amendmentRead.ts | amendments.ts; migration 065 amendment_read | Full effective plan, before/after snapshots, exact string cents, incident/amendment pages, nulls, schedule and gates. |
| POST /api/v1/shipments/{id}/amendments | amendmentCommands.ts | amendments.ts; migration 065 amendment_propose | 201 new receipt includes financeRequired; 200 replay omits that field and returns current stored state. |
| POST /api/v1/shipments/{id}/incidents | incidentProposal.ts | amendments.ts; migration 065 incident_report | 201 reported version 1 vs 200 current-state replay, exact ID/status/version/replayed. |
| POST /api/v1/shipments/{id}/expenses | unplannedExpense.ts | expenses.ts; migration 065 replaces expense_propose | 201 proposed version 1 vs 200 current-state replay; preserve all callers and exact request cents. |

The backend contract inventory now separately records these six known gaps and rejects unexpected additions, missing routes, or a stale known-gap set. Existing nine shared contracts remain required; no successful contract assertion has been weakened. A passing inventory with the known gaps does NOT constitute complete Admin API contract acceptance. All six require actual producer schemas, real serializer fixtures (including original/effective fields, exact nullable values, all replay variants and consumer compatibility), actual OpenAPI generation, type adoption where useful and mandatory checked-in drift verification. Do not generate declarations by hand. The GET execution view returns full row JSON including effective aliases; a narrow schema based only on the Admin decoder would silently strip fields used by other clients. Audit all consumers before changing it.

ENG-03 remains in progress until the six are implemented and fresh generation/contract checks pass. No claim that every other client call site or serializer variant has been exhaustively audited.

## ENG-04: test coverage reconciliation

| Area | Existing assertion evidence inspected | Remaining acceptance or focused test work |
| --- | --- | --- |
| Core registration, KYC, approvals, listing review | 17 named real-stack browser scenarios in production/local/tests/admin.spec.mjs, synthetic review Playwright suite, review/queue component tests | Re-run exact-release browser tests, role/denial/stale cases in new modules; live Firebase and cross-app staging journeys. |
| Shipment execution | operations.test.ts: activation, assignment, self-verification, required evidence | New effective-plan/skip/takeover/receipt regressions; rendered capability/version/plan-revision guard and live role paths still required. |
| Amendment decisions/proposals | amendmentCommands.test.ts: nine proposal kinds, immutable idempotency, two-stage cost decision, resale preflight, closed gates; restricted-amendments.test.mjs: real HTTP authorization, conflict/replay, gate denial, unchanged ledger | New contradictory fresh receipt regression; real browser all nine kinds, stale snapshots, reviewer and finance separation, evidence selection. |
| Incident and expense proposals | incidentProposal.test.ts, unplannedExpense.test.ts: immutable payload and idempotency | New incident decision receipt-status regression; component/browser confirmation, recovery and evidence; financial resolution remains policy-blocked. |
| Cancellation and Treasury | adminReviewModels.test.ts: refund gate/source, exposure arithmetic, overdue basis; treasuryPolicy, fundingReconciliation, financialOverview tests | Maker-checker and cancellation/refund browser flows, lost response/replay and original-source evidence; certified reconciliation and settlement still incomplete. |
| Operations reporting | operationsReporting.test.ts, amendmentRead.test.ts: effective dates, exact cents, immutable snapshots, malformed payload denial | Real UI overdue/dashboard, reporting across revisions and actual accessibility. |
| Staff/audit/notifications | staffIdentity, adminNavigation, auditInbox tests and prior recipient-isolation browser scenario | Existing staff lifecycle, owner audit export and role revocation browser acceptance; policy decisions separate. |
| New work not implemented | Counterparty verification, Broker terms acceptance, template publication, independent settlement | Test after implementation; cannot claim acceptance of absent commands. |

ENG-04 is in progress: targeted regressions authored; full component/browser matrix and actual execution remain open.

## ENG-06: confirmed source defects corrected

1. **Effective Step execution projection:** migration 065 leaves original sequence_no, owner_kind and owner_user_id intact, returning effective_sequence_no, effective_owner_kind and effective_owner_user_id separately. Old Admin decoding used original values, so reorder/owner/assignment amendments were not reflected, including explicit unassignment. Decode effective values strictly, reject duplicate identities/sequences and missing effective data. Treat skipped predecessors as complete and follow the server's operations takeover rule. UI uses the existing server-reported operations capability (operations or owner) before offering/executing transitions; checks selected plan and execution revisions and still relies on server authorization/funding gates. No new financial capability or gate change.
2. **Execution receipt:** migration 065 returns shipmentId, version and derivedStage. Previously any successful JSON was accepted. Require matching shipment and exactly next execution version before reporting success; malformed receipt leaves the command unresolved and requires refresh, never automatic replay.
3. **Amendment/incident receipt:** fresh amendment receipt must be proposed/version 1, while replay can reflect later stored state. Incident decision receipt must match requested review/reject/resolve outcome and version, never authorize financial execution. Negative tests authored.

Do not treat these fixes as accepted until actual tests run. Added/amended Step evidence remains a separate residual (original-plan requirements vs effective evidence selection), as do rendered UI role and stale-plan tests. No backend policy or SQL changes; no generated declaration drift intentionally introduced.

## Next

- Implement six producer response schemas and serializer tests with all existing consumers preserved; regenerate checked-in declarations from the actual locked build, not handwritten output.
- Add dedicated rendered component and real browser scenarios for changed effective steps, takeover, skipped predecessors, capability denial, stale plan and malformed receipt; execute the authored regressions.
- ENG-05 requires exact main browser acceptance after engineering changes; ENG-07 dependency security still open.


## Producer implementation — candidate checkpoint

Added `production/backend/src/shipment-response-contracts.ts` and registered all six response schemas on existing routes. Preserve complete original and effective execution Step rows, nullable schedule/ownership, history, immutable snapshot exact string cents and initial/replay receipt differences (including financeRequired only on initial amendment). Raw legacy numeric cost fields preserved, not represented as newly exact financial amounts. Added 16 Fastify serializer fixtures, explicit required success-status checks and restricted HTTP producer comparison/replay checks. Six known gaps removed from expected-missing set but operation identities retained. No source schema generation shortcut or CI check relaxation. Still requires actual generation, artifact recovery, checked-in declaration byte comparison and fresh tests. No merge/acceptance until passed.


## Group 01 generated-contract and CI checkpoint

Candidate `6ea257d740084a86a754b19b778acb47483aba62` completed nine of ten PR workflows successfully. Admin build/typecheck and 129/129 unit tests passed (48996442812); backend integration (48996442774), PostgreSQL 18 integration (48996442809), database validation (48996442833), Investor validation (48996442825), calculator (48996442792), adapter tests (48996442836), staging security scripts (48996442861), and backend dependency evidence (48996442900) passed. The dependency run includes actual registry advisory verification and immutable container/workflow checks; Admin-specific dependency advisory review remains separate. Contract run 48996442828 passed generation, reproducibility and all contract tests including the 16 shipment serializer fixtures; inventory: 129/129 scoped operations contracted, six of six new shared operations, zero known gaps. It failed only the required tracked declaration diff. The generated artifact ID 16625971626 is retained; the actual runner's six-hunk git diff was applied verbatim to the original declaration blob with every context/deletion line and hunk size checked. New Git blob `cf6a8bf44cf8dbc27b7a91b431837b10cea952be` matches the runner diff's generated blob prefix `cf6a8bf`. No manual schema edits or gate changes. Fresh PR CI must verify byte equality and generated-type compatibility. Browser acceptance on the exact final main SHA is still pending; ENG-03/04/06 remain in progress, ENG-05/07 remain open. No deployment or live gate activation.


## Group 01 further regression and security iteration

ENG-03 verified on candidate `ee0e5f947501a6bcecfffa36cb6f9476cf949500`: [contract workflow 48997686521](https://github.com/shabibmr/shehnat/actions/runs/48997686521) passed deterministic generation, exact tracked declaration diff, all scoped 129/129 success contracts, serializer fixtures and generated-type typecheck. Backend integration, PG18 restricted runtime, database validation and Admin build also passed on this revision. Browser jobs were deferred, not passed. ENG-04/06: further corrective source changes use current effective-plan requirements (including newly added Steps), fail closed for mismatched plan revisions/requirements, retain original optional evidence and use the same permission/version/evidence confirmation guard for UI and mutation. Added five rendered action-control tests and two focused unit cases. ENG-07: add actual registry advisory check for both runtime and full locked Admin dependency graph using the existing strict audit parser; no auto-fixes or dependency changes. New changes require fresh CI. Exact-final-main browser acceptance remains open, as do dedicated live browser scenarios and staging UAT. Prior scope's raw execution numeric cost limitation remains unchanged.


## Dependency remediation checkpoint — ENG-07

Admin CI [48998148185](https://github.com/shabibmr/shehnat/actions/runs/48998148185) on `5c04094fe7946681f52c17d40950c4626a5b176b` passed typecheck, build and 136/136 unit/component tests (38 files). The new registry advisory check correctly failed: runtime 4 high package entries (firebase, @firebase/firestore, @firebase/firestore-compat, @grpc/grpc-js); full graph 7 entries (4 high, 1 moderate @vitest/mocker, 2 critical vitest/tinypool). Registry's recommended fixes are firebase 13.5.0 and vitest 5.1.2, both major updates requiring compatibility tests. No claim of seven independent CVEs or exploitation in the deployed Admin; these are advisory-affected dependency entries. A temporary PR-only generation step requests the two exact versions from the npm registry with lifecycle scripts disabled, prints the complete actual package/lockfile diff and deliberately preserves the tracked-file gate. Remove this temporary step after applying the actual generator diff; do not merge while it exists. No forced audit fix, manual lockfile fabrication, audit suppression, or changes to financial controls. Fresh full audit, actual generation, typecheck and all applicable tests must pass before merge. ENG-07 remains in progress and release-blocking.


## Dependency lockfile remediation — candidate

The npm registry successfully generated the exact Firebase 13.5.0 and Vitest 5.1.2 dependency manifest and lockfile in [Admin run 48998356957](https://github.com/shabibmr/shehnat/actions/runs/48998356957). The deliberately strict tracked-file gate failed because those generated changes were not yet checked in. Reconstructed both generated files directly from the runner's full-index git diff; verified every hunk and both complete Git blob identities (manifest `fdb06b63de4721399c5daeef02eea05112ff7ab3`, lockfile `fc62a0ff0d5af4b32422e3fdb22a24819ad6df8b`). Removed temporary PR-only generation step. No audit suppression or manual dependency fabrication. New candidate must pass locked install, typecheck, full test suite, runtime/full advisory audit, API drift and all applicable CI before merge. Exact-main browser acceptance remains outstanding.


## Dependency acceptance and browser scheduling checkpoint

All eleven workflows passed on candidate `0d9fa96eba71e425b2f0dde5ab01e93116cbc5a4`, including [Admin build and registry audit](https://github.com/shabibmr/shehnat/actions/runs/48998696714), [strict contracts](https://github.com/shabibmr/shehnat/actions/runs/48998696713), [dependency reproducibility](https://github.com/shabibmr/shehnat/actions/runs/48998696721), restricted PG18 and backend integration. Admin runtime and full advisory counts are both zero; 136/136 unit/component tests (38 files), typecheck and production build passed after the locked Firebase 13.5.0/Vitest 5.1.2 upgrade. ENG-07 verified for the audited locked graphs and pinned build references, not a guarantee against unknown vulnerabilities. Added explicit opt-in `Browser-Acceptance: required` main commit trailer and policy unit test. Normal ten-merge batching remains unchanged, manual dispatch still works, PRs still defer, and the exact-main release gate still requires all three actually successful browser jobs. This schedules additional acceptance, never waives it. ENG-04/05/06 remain open for additional browser verification; final merge should use the explicit trailer. No staging deployment, financial gate or migration changes.


## Post-merge browser failure reconciliation

Exact main `8d76af3805f85f496442aa8b0b4386dfefd06bf9`, run [49000220728](https://github.com/shabibmr/shehnat/actions/runs/49000220728): PostgreSQL 18 restricted integration passed; Admin synthetic browser 4/4 passed; Investor browser passed; real-stack browser 15/17 passed, two failed. Both failures were Playwright strict-mode violations when the unscoped `Reason (required)` locator matched the new Terms Offer panel and the separate Decision panel. Scoped the two listing return/reject selectors to the card containing the exact Decision heading. No assertions removed, no timeout increases, no skip, no financial mutation or production-code changes. PR #97 also adds four synthetic amended-Step regressions: effective evidence, capability denial, stale plan revision, foreign receipt. Their PR checks had deferred browser execution; they are authored, not accepted. ENG-04/05/06 remain open until fresh exact-main acceptance including the repaired real-stack tests and new synthetic tests. Other teams advanced main with Investor changes; historical acceptance evidence does not certify that newer revision. No deployment or live financial activation.
