# SHEHNAT Deal Broker — 12-services: Common services and reporting

Status: 0/7 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-093 — Notification inbox
- [ ] DBR-094 — Push and email notifications
- [ ] DBR-095 — Tasks and upcoming shipment activities
- [ ] DBR-096 — Document centre
- [ ] DBR-097 — Listing and shipment reports
- [ ] DBR-098 — Profitability and exposure analytics
- [ ] DBR-099 — Help, support and issue reporting

## Dependencies and ownership

Coordinate event schemas, scoped documents, read models and privacy; verify backend worker/support readiness.

Own the feature module or test scope for this workstream under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-048 — Notifications and action inbox** → DBR-093–095. (P1; 31 Dec). Registration/review, terms, deposit, steps, late shipment, payouts and settlement; secure links and read state.
- **DB-049 — Account settings and support** → DBR-017–018,099,103,106. (P1; 31 Dec). Profile, consent history, locale, accessibility, session/security actions and support; no sensitive logs.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

DBR-095–099 partial: listing-scoped derived action list, owned document metadata/filtering, approved listing cash report and gross comparison, static privacy/reconciliation help, shared SHEHNAT screens and regression tests. DBR-093–094 blocked: no broker notification inbox/read-state API, delivery preferences/device token registration or confirmed delivery worker contract. No fake notifications or support tickets.

Remaining: centralized action inbox and authoritative schedule, secure document preview/download/version history, shipment report/export and atomic analytics, exposure read model, support ticket API and verified contact channels, push/email consent and delivery integration, BLoC/router/session integration, localization, compile/CI/staging. Acceptance boxes unchanged; no PR or merge.

## Corrective checkpoint

SVC-01/09/13/14/15/22/25/27/28 code authored: actor/party/manager guards, current terms deadline, filtering and ordering, document metadata search, exact approved exposure cents (migration 044), bilingual static help/privacy and read-only BLoC. SVC-08/10/11/12/18/19/20/21/29/30/31 partial: bounded cross-listing dashboard, deposit status reminder not payment proof, initial capital excludes overrun, assigned step navigation not authorization, dated tasks only, listing and shipment cash reports with double-read drift checks, funding target proxy not settled profit, route integration/Arabic/tests pending acceptance. SVC-02–07/16/17/23/24/26 blocked: notification inbox/read state/delivery/consent/deep links, general secure preview/version history, authoritative utilization, certified export, support API. SVC-32 compile/CI pending. No acceptance checkboxes changed. No financial or notification side effects. [skip ci].
