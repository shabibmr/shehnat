# SHEHNAT Deal Broker — 01-auth: Authentication, roles and account security

Status: 0/3 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-009 — Firebase authentication and Google sign-in
- [ ] DBR-010 — Account creation and Deal Broker role selection
- [ ] DBR-018 — Account suspension and restriction handling

## Dependencies and ownership

Coordinate session and role contracts with all streams; reuse verified Investor Firebase patterns; real provider configuration and revocation acceptance required.

Own the feature module or test scope for `access/auth` under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-005 — Session security** → DBR-006,009,103. (P0; 15 Dec). Firebase Google login, token freshness, logout/revocation, account switching, secure cache and request isolation.
- **DB-006 — Account and role selection** → DBR-010,017–018. (P0; 15 Dec). Shared party identity, distinct broker permissions, registration eligibility and suspension gates.
- **DB-013 — Broker profile** → DBR-017–018. (P0; 15 Dec). Business and compliance data, exposure, eligibility, version conflicts and approved amendment flows.
- **DB-049 — Account settings and support** → DBR-017–018,099,103,106. (P1; 31 Dec). Profile, consent history, locale, accessibility, session/security actions and support; no sensitive logs.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

- DBR-009/010/018: partial code authored: Firebase provider bootstrap and sign-in, generation-scoped token lease, customer/registration eligibility, role and KYC gating, registration request, logout and typed HTTP writes. Transport regression tests authored.
- Still open: app screen/router wiring, durable logout recovery, server restriction and token revocation tests, native provider configuration, lockfile regeneration, compile/CI and staging. Do not mark accepted. No PR/merge requested.

## Corrective checkpoint

AUTH-01 API client reconstructed; AUTH-03 unified account policy; AUTH-04/05/06 startup and bilingual shared-design sign-in/registration; AUTH-07 onboarding handoff placeholder (Group 02 integration pending); AUTH-08 generation-keyed workspace; AUTH-09/10/12 denial lock, resume refresh, secure logout marker and serialized actions; AUTH-11 iOS callback configuration template; AUTH-13/14 regression tests and bilingual UI. AUTH-02 lockfile regeneration and AUTH-15 compile/test pending Flutter SDK; actual Firebase config/native device verification pending. No acceptance checkboxes changed. No deployment or merge.
