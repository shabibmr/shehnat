# Admin Group 04 — IAM, KYC and compliance completion

Branch: `feat/admin-iam-compliance-completion`

Base: `7622786e407d5bf2605f642b11d7cb3df569e290` (main, 2026-12-12)

Canonical plan: [COMPLETION_PLAN.md](../../COMPLETION_PLAN.md), Group 04. Canonical task IDs remain in [Admin TASKS.md](../../TASKS.md); this file records execution and evidence only.

## Scope

| Package | Work | Current disposition |
|---|---|---|
| IAM-01 | Complete staff enrollment verification. | Existing audited Firebase-identity provisioning CLI (ADM-074). Verify Firebase subject/issuer binding and operator evidence. Live provisioning and provider checks depend on Group 02. |
| IAM-02 | Verify staff role assignment and revocation. | Owner directory and versioned management API/UI exist for existing non-owner staff (ADM-075 candidate). Require fresh concurrency, pending-assignment, final-role and audit acceptance. |
| IAM-03 | Verify server-side permission boundaries for every staff role. | Backend authorization is server-side; perform route/command matrix and explicit denial tests for owner, reviewer, operations and finance. Client navigation is not an authorization boundary. |
| IAM-04 | Complete compliance-check validity handling against approved policy. | **Blocked — policy decision.** The proposed 24-hour window is not approved. Do not encode a duration or treat expired/manual checks as provider verification until approved. |
| IAM-05 | Integrate approved AML and sanctions screening. | **Blocked — provider and compliance policy.** Manual attestations remain explicitly distinct from external screening results. No provider or result may be fabricated. |
| IAM-06 | Complete trading verification requirements. | **Blocked — evidence policy.** Await approved evidence standard and reviewer authority; do not infer verification from uploaded documents or manual notes. |
| IAM-07 | Validate KYC documents, secure preview and review history. | Secure authenticated evidence route, bounded preview and scoped approval history are implemented. Verify MIME/size/signature handling, no-store, session changes, denied access and browser rendering. |
| IAM-08 | Verify Return, Reject, Resubmit and owner-only Reopen. | Backend and client flows exist. Confirm Return permits correction/resubmission, Reject is final, and only owner can reopen with a reason. Cross-app and staging acceptance remain separate. |

## Execution sequence

1. Reconcile current source, generated contracts, migrations and tests against this branch base. Do not merge or cherry-pick historical feature branches.
2. Complete IAM-03 authorization matrix and add only missing focused denial tests. Cover direct API calls, not merely hidden navigation.
3. Verify IAM-01/02 provisioning and staff-management invariants. Preserve Firebase UID binding, audited operator provisioning, no self/owner mutation, no owner grant, no final active-role removal, stale-version checks and pending-review/treasury assignment protection.
4. Verify IAM-07 private document preview and approval history, including cross-party denial, session-change response discard, clean-only evidence, content type/size/signature and browser-specific PDF/image behavior.
5. Verify IAM-08 lifecycle across Investor and Deal Broker: return/resubmit, final rejection, owner-only reopen with reason, stale versions, duplicate/replay and concurrent decisions.
6. Keep IAM-04/05/06 blocked until the required written policy/provider decisions exist. Record decision owner and approved evidence when supplied; do not invent defaults.
7. Run locked install, generated API drift, typecheck, unit/component, backend, database/restricted-runtime and exact browser acceptance on the final candidate. Record exact workflow IDs and SHA.
8. Update the canonical completion plan and task tracker only when the corresponding evidence exists. Open a PR for review; no self-merge.

## Acceptance invariants

- Firebase identity is bound by verified issuer and subject; email alone never links or provisions staff.
- Backend checks current active staff identity, role and permission for every protected operation. UI visibility is convenience only.
- Staff provisioning remains an audited operator process; no public staff enrollment or arbitrary identity-binding endpoint.
- Role/status changes are owner-only, versioned, reasoned and audited; preserve separation of duties and assignment safety.
- KYC documents and history are private, no-store and authorized on every request; no public URL or persistent browser cache.
- Return is correctable; Reject is final; reopening requires owner authority and a reason.
- Compliance validity, AML/sanctions provider status and trading-verification criteria remain unavailable until approved.
- No live Firebase configuration, staging migration/deployment, real customer data, financial activation or gate changes in this group.

## Evidence log

| Date | SHA / PR / workflow | Result |
|---|---|---|
| 2026-12-12 | Base `7622786e407d5bf2605f642b11d7cb3df569e290` | Branch created from current main. Source reconnaissance only; no test or live acceptance claimed. |

## Current blockers

- Group 02: Firebase Identity Platform/MFA configuration and operator access.
- Group 03: restricted staging deployment and synthetic staff/account provisioning.
- Written compliance decisions for IAM-04 and IAM-06.
- Approved AML/sanctions provider, integration contract and compliance operating procedure for IAM-05.
