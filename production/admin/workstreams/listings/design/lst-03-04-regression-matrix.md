# LST-03/04 — regression matrix (pre-implementation)

Status: **test design only**. These are required acceptance cases, not executed tests. Buyer/Supplier purpose expectations remain pending product-policy and A08 confirmation.

| ID | Scenario | Expected result | Layer |
|---|---|---|---|
| LSTV-001 | Read current request with assigned reviewer | Only current request/revision, Buyer/Supplier parties, scoped evidence metadata and decision history returned | SQL + HTTP |
| LSTV-002 | Read as unassigned staff without owner override | Denied; no party/evidence metadata leakage | SQL + HTTP |
| LSTV-003 | Read as authorized owner | Allowed only within approved owner policy and bounded scope | SQL + HTTP |
| LSTV-004 | Party role is broker/manager/unknown | Reject; only Buyer and Supplier accepted | SQL |
| LSTV-005 | Party belongs to another listing revision | Reject; no cross-revision association | SQL |
| LSTV-006 | Evidence is listing-level only, with no party association | Reject as verification evidence | SQL |
| LSTV-007 | Evidence is linked to a different Buyer/Supplier | Reject; no cross-counterparty evidence reuse | SQL |
| LSTV-008 | Evidence document version belongs to a different listing revision | Reject stale/foreign evidence | SQL |
| LSTV-009 | Evidence is owned by a different Broker/account | Reject | SQL |
| LSTV-010 | Evidence is archived, revoked, dirty, quarantined or scan-pending | Reject | SQL |
| LSTV-011 | Evidence purpose does not match the party role's approved purpose set | Reject; do not coerce or infer purpose | SQL |
| LSTV-012 | Required Buyer evidence set is incomplete | Reject verified outcome; exact required set supplied by approved policy | SQL |
| LSTV-013 | Required Supplier evidence set is incomplete | Reject verified outcome; distinct approved set supplied by policy | SQL |
| LSTV-014 | Same filename/name but different or absent document linkage | No verification; names and filenames are never proof | SQL + projection |
| LSTV-015 | Submitted identity/country is complete but no decision exists | Projection remains unverified / not recorded | API + UI |
| LSTV-016 | Client supplies actor UUID different from authenticated actor | Ignore/reject client actor; derive actor server-side | HTTP |
| LSTV-017 | Reviewer assignment revoked before decision | Deny after lock-time authorization recheck | SQL |
| LSTV-018 | Request no longer pending/current | Reject without decision or side effect | SQL |
| LSTV-019 | Request version is stale | Conflict; no decision | SQL + HTTP |
| LSTV-020 | Listing revision changes between read and decide | Conflict; no decision | SQL |
| LSTV-021 | Verification aggregate version is stale | Conflict; no decision | SQL |
| LSTV-022 | Exact command ID + identical normalized payload retried by currently authorized actor | Return original immutable receipt; do not append duplicate | SQL |
| LSTV-023 | Same command ID reused with changed outcome/evidence/reason | Conflict; original receipt unchanged | SQL |
| LSTV-024 | Exact retry after actor loses authorization | Deny; replay must not bypass current authorization | SQL |
| LSTV-025 | Two concurrent decisions use same expected version | Exactly one wins; other gets stale/conflict; no duplicate history | PG17/18 concurrency |
| LSTV-026 | Concurrent evidence archive/revocation and decision | Lock/transaction order ensures decision sees valid current evidence or fails safely | PG17/18 concurrency |
| LSTV-027 | Attempt UPDATE/DELETE/TRUNCATE of decision/evidence history | Runtime role denied; history unchanged | ACL + SQL |
| LSTV-028 | Audit insert fails | Entire decision transaction rolls back; no success receipt | SQL |
| LSTV-029 | Decision is rejected with reason | Immutable rejected receipt and reason; no listing transition | SQL + API |
| LSTV-030 | New evidence arrives after prior rejection | New aggregate version/decision path per approved policy; prior history preserved | SQL |
| LSTV-031 | UI renders submitted party and listing-level evidence only | No verified badge/status inferred; clear distinction between gaps and decisions | Component |
| LSTV-032 | UI receives server-authored verified/rejected state | Displays only state bound to exact request/revision/party and decision ID | Component |
| LSTV-033 | Request/revision/party changes while UI open | Clear stale selection/draft; refetch; never retain old decision context | Component |
| LSTV-034 | Unauthorized user opens detail URL directly | No data/command access regardless of hidden UI controls | HTTP |
| LSTV-035 | Malformed/oversized evidence map or unknown fields | Strict validation failure; no partial writes | HTTP |
| LSTV-036 | Verification command completes | No ledger, escrow, deposit, payout, balance, listing-status or financial-rule changes | SQL invariant |
| LSTV-037 | PG17 and PG18 fresh install | Migration + smoke tests pass after authorized migration exists | Database |
| LSTV-038 | PG17 and PG18 supported upgrade path | Migration + smoke tests pass with retained history | Database |
| LSTV-039 | Broker submission -> staff read -> decision -> consumer read | Exact revision/party evidence and status preserved end-to-end | Integration |
| LSTV-040 | Listing approval/revised-offer consumes verification | Only after A08/B01 approve explicit consumer contract; no implicit bypass or new prerequisite | Integration |

## Required execution evidence before acceptance

- Exact source HEAD and migration identity.
- PG17 and PG18 fresh + supported-upgrade runs with full logs.
- Restricted-runtime tests for read/decide and direct table denial.
- Assignment/owner authorization, stale version, idempotency, replay conflict, lock-order and concurrency evidence.
- Append-only/audit rollback evidence.
- Evidence producer tests proving party + revision + purpose + owner + clean-state binding.
- Admin component/API and browser acceptance on exact integrated HEAD.
- Broker submission and listing-review consumer compatibility.
- Before/after assertions proving no financial or listing-state side effects.

No case in this matrix is claimed as executed. Do not mark LST-03/04 complete based on these design artifacts.
