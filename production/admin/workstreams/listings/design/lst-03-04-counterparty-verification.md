# LST-03/04 — Buyer/Supplier counterparty verification design

Status: **B01-R008 approved preparation only. Not approved DDL, implementation, route, migration, or engineering acceptance.**

Baseline: `main` at `93cf8c11c57db42eedb43f6669c12423ff6aeb92` (2026-12-17 repository snapshot).

## 1. Scope and invariants

Design one versioned verification lifecycle for each Buyer or Supplier party attached to a listing review. The lifecycle is independent of listing approval and independent of Deal Broker registration/trading-profile attestation.

Hard invariants:

1. A verification decision is bound to one approval request, one immutable listing revision, and one exact `listing_parties.id` row whose role is Buyer or Supplier.
2. Evidence is explicitly associated with that party, revision, purpose, document-version ID, owner and clean/active state. Listing-level evidence counts or filenames never establish party linkage.
3. Buyer and Supplier have distinct, policy-approved evidence-purpose sets. The exact required set and producer mapping are **unresolved pending A08**; no inferred requirements are authorized.
4. Outcomes are explicit server-authored states (at minimum `verified`, `rejected`, with missing/returned/in-review represented as workflow states only if policy confirms). Every terminal decision requires a reason/note and actor.
5. Decision history is append-only. Corrections create a new decision/version; they never mutate or delete a prior decision.
6. Current actor authorization and review assignment are checked on every command, including idempotent retries. Client-supplied actor identity is never trusted.
7. Expected request version and current listing revision are checked while holding the canonical locks. Stale commands fail without a decision.
8. A command ID is idempotent only for the same normalized payload and same authorization context; reuse with a different payload conflicts.
9. No verification command writes listing status, offers, ledger, escrow, deposits, payouts, balances, financial rules, or any financial activation state.
10. UI projections are read-only until a separately leased server command/API exists. No local checkbox or file presence may be represented as verified.

## 2. Existing surfaces and boundaries

- Main already has a read-only `CounterpartyReviewPanel` projection. It separates Buyer/Supplier rows for the current review revision but displays listing-level evidence references and explicitly does not bind evidence to an individual party or claim verification.
- PR #206 adds missing-information gaps to that read-only projection and tests that a complete identity projection still has no `verified` field. This is useful read-model work, not a verification lifecycle.
- PR #207 adds a local manual trading-evidence attestation guard for the Deal Broker manager-registration flow, bound to request/application/version/evidence and API session. That guard is not server-authoritative counterparty verification and must not be reused as such.
- PR #206 and #207 both modify `production/admin/src/pages/ManagerReviewPage.tsx`; this is an explicit integration conflict to resolve before either branch is consolidated.
- A08 owns `production/backend/src/listing-review.ts` and its trade/listing review SQL signatures. No edits or ownership transfer are proposed here.
- B01 retains `production/backend/src/app.ts`, shared DB registration/coordination, and generated API contract coordination. No edits are proposed here.
- #154 touches Admin `endpoints.ts`; #121/#183 overlap `app.ts` and generated schema; #121/#124/#183/#191 overlap generated schema. No edits to these files are proposed here.

## 3. Proposed logical model (not DDL)

### Verification aggregate

One aggregate per `(approval_request_id, listing_version_id, listing_party_id)`, with a monotonically increasing aggregate version. Party role and immutable party ID are captured at creation and revalidated on every decision.

Suggested logical fields:

- `verification_id` — immutable aggregate UUID.
- `approval_request_id`, `listing_version_id`, `listing_party_id`.
- `party_role` — server-derived `buyer` or `supplier`.
- `version` — optimistic concurrency version.
- `current_decision_id` — pointer/projection only; history remains append-only.
- `created_at`, `updated_at` — database timestamps.

### Immutable decision receipt

Suggested fields:

- `decision_id`, `verification_id`, `approval_request_id`, `listing_version_id`, `listing_party_id`.
- `expected_version`, `resulting_version`, `outcome`, `reason_code`, `reason_note`.
- `reviewer_id` (server-derived), `reviewer_assignment_id` if applicable, `decided_at`.
- `command_id`, `normalized_payload_hash`.
- `audit_event_id` or equivalent same-transaction audit binding.

### Evidence association

Each decision's evidence association should retain:

- `decision_id`, `listing_version_id`, `listing_party_id`.
- `purpose` (controlled vocabulary agreed with A08).
- `document_version_id` and producer/link identity.
- immutable evidence metadata snapshot needed to explain the decision (never raw bytes/storage key in the read projection).
- verified owner, active status, clean scan state and producer linkage at decision time.

Evidence must be an existing eligible document version explicitly linked to this exact party and listing revision. The current generic listing-evidence producer is listing-version scoped; it is insufficient by itself. If the existing producer cannot express party association, a separately approved producer/association design is required before a decision command can accept that evidence.

## 4. Proposed SQL/API contract for B01/A08 review

These names and signatures are proposals for review only. They do not reserve paths, SQL identities, privileges, migration IDs, or HTTP routes.

### Read projection

`staff_listing_counterparty_verification_read(uuid p_actor_id, uuid p_approval_request_id)`

Returns bounded rows for the authorized current review:

- request ID and current request version;
- current listing revision ID/version;
- Buyer/Supplier party row IDs, role, country and submitted identity projection;
- verification aggregate version and append-only decision summary;
- evidence association metadata scoped to party + revision + allowed purpose;
- pagination/cursor metadata if the party/evidence count requires it.

Must not return storage keys, raw document bytes, unrelated counterparties, or unrestricted listing evidence. Actor is derived by the trusted backend adapter; never accepted from the HTTP body.

### Decision command

`staff_listing_counterparty_verification_decide(uuid p_actor_id, uuid p_approval_request_id, integer p_expected_request_version, uuid p_listing_party_id, integer p_expected_verification_version, text p_outcome, text p_reason_code, text p_reason_note, jsonb p_evidence_by_purpose, uuid p_command_id)`

Returns a durable receipt with decision ID, resulting aggregate version, outcome, exact request/listing/party binding, audit reference, and replay indicator.

Validation order (subject to A08 lock-order review):

1. Establish trusted actor and current staff permission.
2. Acquire canonical request/listing locks in the existing A08 order; do not introduce a new reverse lock edge.
3. Recheck request is current/pending, request version and listing revision match, and actor is assigned/authorized for this review.
4. Recheck party belongs to this request's exact listing revision and role is exactly Buyer or Supplier.
5. Validate outcome/reason policy and role-specific required evidence purposes.
6. Validate every evidence document version is active, clean, owned/linked by the correct Broker/account and explicitly associated with this party and revision; reject foreign, archived, dirty, wrong-purpose, duplicate or stale evidence.
7. Reauthorize before replay resolution. Exact same command ID + same normalized payload returns original receipt; same ID + different payload returns conflict.
8. Append decision, evidence associations and audit record atomically; update only the verification aggregate projection/version.
9. Do not mutate listing status or any financial/business execution state.

### Constraints and privileges (proposal)

- Append-only decision and evidence-history tables; reject UPDATE/DELETE/TRUNCATE for runtime roles.
- Unique command ID within the appropriate tenant/domain scope; unique decision/purpose/document association.
- Composite foreign keys or equivalent constraints bind party to the same listing revision and approval request.
- Indexes for `(approval_request_id, listing_version_id, listing_party_id, created_at, decision_id)` and command replay lookup.
- No PUBLIC grants, no direct runtime DML, no broad SECURITY DEFINER. If a narrow definer is required, A01/B01 must review fixed search_path, owner, execute grants and transaction semantics.
- Audit failure aborts the decision transaction; no success receipt without durable audit.
- Exact replay returns prior receipt only after current authorization has been re-established.

## 5. Buyer/Supplier policy matrix — intentionally unresolved items

| Dimension | Buyer | Supplier | Decision owner |
|---|---|---|---|
| Party role | `buyer` | `supplier` | A08 confirms source enum |
| Required evidence purposes | Must be separately specified | Must be separately specified | Product/policy owner + A08 |
| Country/jurisdiction checks | Explicit current rule required | Explicit current rule required | A08 / compliance |
| Evidence owner/link | Exact party + revision | Exact party + revision | A08 producer contract |
| Rejection reason vocabulary | Controlled, explicit | Controlled, explicit | Product/policy owner |
| Re-review after evidence change | New aggregate version / new decision | New aggregate version / new decision | A08 |
| Effect on listing approval | No implicit effect until consumer contract approved | No implicit effect until consumer contract approved | A08 + B01 |

Potential document purpose labels such as purchase order, sales order, trade licence, identity, address, or trading profile are examples for policy discussion only; they are not approved requirements. Do not encode these labels into production or fixtures as mandatory until the evidence producer and role policy are signed off.

## 6. HTTP adapter proposal

Only after B01 route lease and generated-contract coordination:

- `GET /api/v1/staff/listing-reviews/:id/counterparty-verification`
- `POST /api/v1/staff/listing-reviews/:id/counterparty-verification/decisions`

Backend adapter should derive actor from authenticated session, validate schema strictly, enforce request/body size bounds, use no-store responses, and map stale version/replay conflict/authorization/evidence failures to stable non-leaking error codes. No route is authorized by this document.

## 7. Required A08/B01 decisions before implementation

1. A08 confirms canonical lock order, pending/current review semantics, assignment/owner authorization predicate, party table identity, evidence producer and whether party-level evidence association already exists.
2. A08 defines Buyer and Supplier purpose sets, country checks, eligible document states, and whether a rejected/returned decision can be resubmitted on the same aggregate.
3. A08 defines how a current verified result is consumed by listing approval/revised-offer flows. Verification must not silently become an approval prerequisite or bypass existing checks.
4. B01 reconciles all retained branches and active PR write sets, then grants exact path leases for backend module/test, Admin API/component/test/page, DB migration/smoke test, and coordinated app.ts/generated schema changes.
5. B01 assigns a migration identity only after exact SQL design, retained migration blob/order comparison and fresh read-only applied-history evidence.
6. A01 reviews role/ACL and restricted-runtime posture; B01 reviews transaction, lock and integration safety.

## 8. Explicit non-goals

No implementation code, SQL migration, route registration, generated contract, production UI command, staging/live database write, CI run, merge, deployment, or financial activation is included in this preparation package.
