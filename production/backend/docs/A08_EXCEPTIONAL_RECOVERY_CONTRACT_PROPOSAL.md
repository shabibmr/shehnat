# A08 Group 09 — proposed exceptional recovery contracts

Status: PROPOSED, not approved or executable. No migration identity allocated.
Baseline: b2832081d76e299422f2897a2f5ab0786bb51995; PR #160. Canonical BE-20-R1–R5, BE-22-R2, IBD-15, IBD-M4 remain open.
A05 owns monetary effects; A01 actor eligibility; A02 consent; A04 projections; A06 events.
Existing A05 reservations 217/218 must not be reused.

## Proposed SQL interfaces for coordination (not DDL)

| Function | Returns | Intent |
|---|---|---|
| public.incident_reclassification_propose(uuid,uuid,integer,jsonb,text) | jsonb | actor, incident, expected version, typed evidence proposal, idempotency key |
| public.incident_reclassification_decide(uuid,uuid,integer,text,text) | jsonb | actor, proposal, expected version, approve/reject, reason |
| public.incident_recovery_claim_propose(uuid,uuid,integer,jsonb,text) | jsonb | actor, incident, expected version, typed insurance/salvage claim, idempotency key |
| public.incident_recovery_claim_decide(uuid,uuid,integer,text,text) | jsonb | actor, claim, expected version, approve/reject, reason |
| public.incident_recovery_receipt_source(uuid,uuid) | jsonb | internal operator actor and approved claim; validates exact linked verified receipt |
| public.incident_combined_recovery_source(uuid,uuid,jsonb) | jsonb | internal operator actor, incident and explicit ordered claim/version identities; nonposting source manifest |

No new public grants or HTTP routes until B01/A01/A04 contract agreement. Internal source helpers are not executable by PUBLIC or ordinary trade runtime. Fixed search_path, qualified objects, restricted grants, transactional lock ordering reviewed with A01/A05. Existing v11_recovery_receipt_source(uuid) is a potential receipt validator only for its supported sale receipt source; insurance/salvage must not masquerade as sale receipts. A05/B01 must approve a compatible typed receipt source if existing source cannot represent them.

## Immutable evidence and lifecycle proposal

Reclassification proposal: incident ID/version, shipment ID, original approved listing version, prior classification approval ID and pinned rule version, proposed buyer party ID, verified identity document version and digest, market assessment document/version and digest, owner approval identity, consent document version and receipt identity for each required actor, proposed effective timestamp, prior invoice/receipt references and proposed disposition code. Do not copy current shareholder role into historical approval or invent consent. Effective-time and consent requirements require explicit owner policy decision. No backdating or retrospective monetary change by default; reject unresolved policy. Preserve original listing version, approval, journals, allocations and distributions byte-for-byte.

Insurance/salvage proposal: incident ID/version, shipment/listing version, kind, external claim/disposal reference and namespace, claimant, payer and beneficiary identity, currency, exact minor-unit claimed amount, evidence purpose and immutable clean document version/digest, verified receipt and incoming claim identity (when present), original invoice/receipt references, maker identity, created timestamp, expected version and canonical request digest. No assertion of insurer acceptance, disposal completion or receipt merely from uploaded proof. No invented provider integrations.

Proposed decisions: immutable versioned approval or rejection bound to exact candidate digest, independent eligible reviewer (not maker), current permission and policy checks inside transaction. Stale candidate or changed intent conflicts; exact retry returns original decision without reauthorizing execution. No generic incident resolve bypass. Reject missing, foreign, revoked, unclean or mismatched evidence. Approval of evidence is not authorization to post funds. All responses carry financialExecutionAuthorized:false until a separate authorized A05 execution command.

Combined recovery source: explicit approved claim IDs/versions and independently verified receipt identities, same incident/original listing and currency, sorted canonical digest, exact integer amounts, no duplicate receipt or bank namespace/reference, no reuse of already consumed amount. Reconcile original receipts and prior recovery allocations via A05 authoritative records. Partial/excess/combined disposition, pre/post-settlement treatment, classification of Treasury profit and closure remain policy decisions. A08 must not calculate or post allocations. Source helper returns validated manifest only; fail closed when unsupported.

## Acceptance requirements

- Restricted runtime: deny foreign actor, expired/revoked eligibility, self-review, stale version, conflicting idempotency, missing consent/evidence, wrong shipment, duplicate claims/receipts, unsupported source type.
- Positive evidence-only cases for each approved kind; concurrent review and replay; exact receipt/digest binding; verify no change to historical approvals, listing versions, journals, ledger entries, balances, allocations or distributions.
- Combined recovery: reject duplicate, cross-incident, mixed currency, unsupported partial/excess or already consumed source. A05 owns monetary conservation and positive posting tests.
- PG17/18 disposable acceptance, restricted role grants, API drift and exact-head CI; integrated B01 acceptance separate from staging UAT. No deployment, live migrations, gate activation or merge.
- BE-22-R2: compliance hold accounting, zero-escrow completion and correction handling remain A05 financial authority; A08 supplies immutable incident evidence only. No automatic debit or offset.

## Decisions requested

B01: approve/revise exact signatures, schema ownership, lock order, typed evidence purposes and migration identities after retained/applied inventory. A05: confirm typed receipt producer, original receipt disposition and combined consumption contract. A01/A02: confirm actor eligibility and consent binding. Owner: decide prospective/retrospective classification, effective-time and consent, claim/payer proof, partial/excess/combined allocation and closure. Until confirmed, no DDL, positive posting or claims of implementation acceptance.
