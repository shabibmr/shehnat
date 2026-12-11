# SHEHNAT Deal Broker — 02-onboarding: KYC, registration and onboarding

Status: 0/7 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-011 — Identity verification and KYC
- [ ] DBR-012 — Individual trader registration
- [ ] DBR-013 — Trading company registration
- [ ] DBR-014 — Business and trading evidence uploads
- [ ] DBR-015 — Registration submission and approval tracking
- [ ] DBR-016 — Returned application correction and resubmission
- [ ] DBR-017 — Profile, exposure limit and eligibility management

## Dependencies and ownership

Depends on auth contracts, approved deed and document types, scanner and Admin reviewer lifecycle.

Own the feature module or test scope for `onboarding` under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-006 — Account and role selection** → DBR-010,017–018. (P0; 15 Dec). Shared party identity, distinct broker permissions, registration eligibility and suspension gates.
- **DB-007 — Personal identity and KYC** → DBR-011. (P0; 15 Dec). Reuse approved identity where permitted; new KYC and renewal; no duplicate party.
- **DB-008 — Broker registration form** → DBR-012–013. (P0; 15 Dec). Individual/business paths; legal and trading details, residence/registration country, signatory and trading history; reconcile API and approved policy.
- **DB-009 — Evidence upload** → DBR-014. (P0; 15 Dec). Private authorized uploads, scan failures, limits, progress, retries, versioned evidence and isolation.
- **DB-010 — Agreements and declarations** → DBR-014–015. (P0; 15 Dec). Approved terms/deed, versioned consent and evidence; legal text/document requirements need approval.
- **DB-011 — Submit and recover** → DBR-015. (P0; 15 Dec). Create manager_registration, save permitted progress, submit with versioning and duplicate-safe recovery.
- **DB-012 — Review status and resubmission** → DBR-015–016. (P0; 15 Dec). Pending/approved/returned/rejected, reason/history; only returned can resubmit, rejected final unless owner reopens.
- **DB-013 — Broker profile** → DBR-017–018. (P0; 15 Dec). Business and compliance data, exposure, eligibility, version conflicts and approved amendment flows.
- **DB-049 — Account settings and support** → DBR-017–018,099,103,106. (P1; 31 Dec). Profile, consent history, locale, accessibility, session/security actions and support; no sensitive logs.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

Partial code authored: DBR-011–017 domain validation, own application reads and draft creation, scanned document upload, identity and broker submissions, returned/final rejection guards, profile reads and a read-only status screen. Regression tests authored. No acceptance checkboxes changed.

Remaining: full identity and individual/company forms, file picker and legal/deed presentation, approved company-specific fields and deed contract, renewal and amendments, recovery of uncertain submissions, profile/exposure UI, BLoC/router/session integration and localization. POST is injected from Group 01; no duplicate transport. Compile, CI, scanner and staging acceptance pending. No PR or merge.

## Corrective checkpoint

ONB-02/03/06/08/10/11/12/16/17: onboarding stepper, identity form, private file selection/upload, legal viewer and explicit consent, age guard, versioned read-after-error recovery, returned edit form and separate BLoC events/states using shared design. ONB-04/05/09: individual form and trader type selection authored; final manager submission intentionally disabled pending approved deed and company contracts. ONB-07/13/14/15/18/19 partial: identity evidence reuse, current reasons, profile and raw approved limit, expiry notice, bilingual form, unit tests. ONB-01 session-generation handoff interface authored; actual Branch 01 shell mounting remains integration work (no cross-branch merge). ONB-20 compile/test and lockfile regeneration pending. No acceptance boxes changed. No deployment or merge.
