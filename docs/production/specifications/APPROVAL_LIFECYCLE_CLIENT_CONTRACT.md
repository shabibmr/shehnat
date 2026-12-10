# Approval lifecycle client contract
Requires database migrations 041–043 and corresponding backend. Not deployed to staging yet.

## Registrations
GET /api/v1/me/applications returns items with id, application_type, status, current_revision, version, created_at and nullable decision_reason. Only the authenticated applicant's records are returned. Reasons for returned/rejected applications are participant-visible; staff must not include internal-only investigation details.
- draft / returned: submit using the existing application ID and latest application version, with complete corrected data and evidence.
- submitted / under_review: read-only; await decision.
- rejected: read-only; no new draft bypass or direct resubmission. Contact support for exceptional owner reopening.
- approved / withdrawn / unknown: no submission action.
Use POST /api/v1/me/applications/:id/submit for identity KYC and POST /api/v1/me/manager-applications/:id/submit for Deal Broker. On 409 reload authoritative state; do not automatically replay mutations.

## Listings
Returned: POST /api/v1/me/listings/:id/reopen with current listing version, save a new plan revision, then submit. Rejected: terminal, no reopen/edit/submit. Revised terms acceptance creates a new revision and review; decline remains returned. Do not reuse old approval request IDs or versions. A 409 reopen_not_returned means refresh state. Unknown status: fail closed. All eligibility and financial checks remain server-side.

## Admin
GET /api/v1/me returns canReopenRegistrations (owner capability). GET /api/v1/staff/registrations/rejected returns up to 100 rejected identity KYC/manager registrations, including application ID, revision, application version and participant-facing reason. POST /api/v1/staff/registrations/:id/reopen requires application version and nonblank reason up to 1000 characters; result is returned, never approved. Old review remains closed. Backend independently verifies owner; client capability is only UI gating. For Return/Reject require nonblank participant-facing reason. Listing rejection cannot be reopened by this route.

## Remaining work
Full Investor status and submission form integration, Deal Broker app screens, UI tests and concurrent command tests remain open. Do not enable these actions against pre-migration staging.
