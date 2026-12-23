# Investor illustrated redesign — implementation task register

**Status:** Planned; no task is represented as implemented or accepted by this document. 118 additive tasks: all 108 original tasks (18 workstreams, six per workstream) plus 10 coordination tasks (IR-P01–10). Each checklist item includes a concrete deliverable or verification outcome; closure requires exact-head code/evidence, canonical trace and review per [Implementation plan](IMPLEMENTATION_PLAN.md).

Preserve the original Investor requirements, 71 logical screens, 134 audit findings, 18 parent tasks, existing residuals and all security/financial gates. The IR identifiers supplement rather than replace the canonical task identifiers. Map task-to-screen/finding/parent with actual code during IR-01. Use the [Light theme reference](LIGHT_THEME_SCREEN_SPEC.md) for first visual review.

Record owner, dependency, status, commit SHA, executed tests/CI links, visual evidence and remaining caveats for each task before closure. Assign actual owner and exclusive write set before implementation using the [parallel execution and dependency model](IMPLEMENTATION_PLAN.md#51-parallel-execution-model-and-dependency-graph); coordinate with Backend, Design, Compliance and acceptance owners when required. Normal/demo parity, per-feature tests, approved shared contracts and exact-head integration evidence apply to every workstream. Implementation remains on the dedicated draft PR; do not merge or deploy without explicit approval.

## IR-01 — Baseline and reuse

- [ ] **IR-01.01** — Pin manual-test head, inventory project instructions, CI and design tokens.
- [ ] **IR-01.02** — Record exact logical-to-runtime mapping for all 71 screens and trace 18 existing INV parents and 134 findings.
- [ ] **IR-01.03** — Review #188 per-file diff and classify reuse, adaptation, conflict or supersession without changing that PR.
- [ ] **IR-01.04** — Coordinate #211 milestones and #193/#204 overlapping dependencies with owners; preserve their accepted contracts.
- [ ] **IR-01.05** — Identify current UI pain points using narrow/wide screenshots and signed-in, restricted and demo states.
- [ ] **IR-01.06** — Publish baseline matrix with exact SHA, dependencies, unresolved items and owner decisions.

## IR-02 — Design system and visual assets

- [ ] **IR-02.01** — Audit Modern v2 tokens and retain accessible color contrast in Light and Dark themes.
- [ ] **IR-02.02** — Define spacing, typography, cards, headings, buttons, financial amount and status patterns.
- [ ] **IR-02.03** — Recover approved nine-concept atlas; export production illustrations individually with transparent backgrounds and documented provenance.
- [ ] **IR-02.04** — Specify semantic illustration placements; avoid misleading growth, guarantee or profit symbolism.
- [ ] **IR-02.05** — Build reusable illustration, empty-state, skeleton and status components with responsive size bounds.
- [ ] **IR-02.06** — Review reference Home and Details with owner; record exact design version, deviations and accepted assets.

## IR-03 — Navigation and shell

- [ ] **IR-03.01** — Map existing routes and deep links to Home, Explore, Investments, Wallet and Account.
- [ ] **IR-03.02** — Implement adaptive shell/bottom navigation for mobile and accessible wide navigation without deleting routes.
- [ ] **IR-03.03** — Keep inbox reachable from Home/header and back-stack behavior predictable.
- [ ] **IR-03.04** — Retain go_router authentication, eligibility and session redirect guards across nested routes.
- [ ] **IR-03.05** — Preserve existing deep links, route parameters, notification targets and browser history.
- [ ] **IR-03.06** — Regression-test navigation in signed-out, onboarding, restricted, verified and demo sessions.

## IR-04 — Authentication and onboarding

- [ ] **IR-04.01** — Simplify welcome and sign-in layout without changing authentication providers.
- [ ] **IR-04.02** — Preserve registration, consent, sign-in recovery and existing validation contracts.
- [ ] **IR-04.03** — Show actionable loading/errors/retry and prevent repeated submissions.
- [ ] **IR-04.04** — Preserve token refresh, logout fencing, revocation and cross-session protection.
- [ ] **IR-04.05** — Retain accessible legal documents, localization and security disclosure.
- [ ] **IR-04.06** — Test auth failure, stale response, revoked token and identity switch across platforms.

## IR-05 — KYC and verification

- [ ] **IR-05.01** — Present step-by-step verification checklist with authoritative status and next action.
- [ ] **IR-05.02** — Reuse current profile, identity and KYC forms/validators; retain all required fields.
- [ ] **IR-05.03** — Preserve secure upload, preview, retry, rejection/resubmission and permission handling.
- [ ] **IR-05.04** — Show explicit pending, rejected, approved and restricted states from server.
- [ ] **IR-05.05** — Preserve gating and staff-reviewed decisions; never infer verification locally.
- [ ] **IR-05.06** — Test document upload in demo and normal, interrupted recovery, rejections and eligibility redirects.

## IR-06 — Home

- [ ] **IR-06.01** — Implement Light theme Home per screen specification with compact header and inbox.
- [ ] **IR-06.02** — Show wallet and investment summary using authoritative values; mask balances consistently.
- [ ] **IR-06.03** — Prioritize one contextual next action for each eligibility/state combination.
- [ ] **IR-06.04** — Display curated eligible opportunities with transparent status, amount and risk disclosure.
- [ ] **IR-06.05** — Present recent activity and progress without redundant cards; preserve navigation.
- [ ] **IR-06.06** — Test zero-data, active, failed, partial, restricted, loading, error and wide/narrow states.

## IR-07 — Explore and opportunity details

- [ ] **IR-07.01** — Make opportunity discovery searchable/filterable using supported discovery contracts.
- [ ] **IR-07.02** — Implement concise cards with title, shipment status, eligible amount and transparent details.
- [ ] **IR-07.03** — Build illustrated Details hero, business description, shipment progress, required disclosures and terms.
- [ ] **IR-07.04** — Preserve #210 quantity, unit and amount transparency and authoritative status; reconcile #204 as applicable.
- [ ] **IR-07.05** — Keep one eligibility-aware primary action; show why continuation is blocked when applicable.
- [ ] **IR-07.06** — Test expired, full, cancelled, sold, restricted, unavailable and stale/reloaded opportunity states.

## IR-08 — Calculator and participation

- [ ] **IR-08.01** — Reuse authoritative opportunity values and existing calculator contracts.
- [ ] **IR-08.02** — Guide amount entry, evaluation, explicit terms/consent and confirmation with progressive disclosure.
- [ ] **IR-08.03** — Retain exact-cent validation, rounding, loss scenarios and amount limits; never imply guaranteed returns.
- [ ] **IR-08.04** — Preserve eligibility and available-wallet checks; avoid duplicate commands and retain idempotency.
- [ ] **IR-08.05** — Keep calculator prefill handoff, consent isolation, retry and immutable receipt behavior.
- [ ] **IR-08.06** — Test arithmetic boundary cases, insufficient funds, stale eligibility, repeated tap, unknown result and identity isolation.

## IR-09 — Investments and shipment progress

- [ ] **IR-09.01** — Simplify holdings list with meaningful status, filters and exact authoritative amounts.
- [ ] **IR-09.02** — Create details with shipment timeline; reuse accepted #211 milestone projections rather than duplicate logic.
- [ ] **IR-09.03** — Separate invested principal, realized returns, pending values and settlement history using canonical projections.
- [ ] **IR-09.04** — Retain loss, cancellation, refund and recovery disclosures and document access.
- [ ] **IR-09.05** — Preserve pagination, empty states, eventual consistency, retry and session-specific visibility.
- [ ] **IR-09.06** — Test active/settled/loss/refund/cancellation/late recovery/partial and unavailable states against real contracts.

## IR-10 — Wallet and transactions

- [ ] **IR-10.01** — Build wallet overview with available/held/other authoritative balances and clear statement access.
- [ ] **IR-10.02** — Guide approved funding methods including transfer/cash proof upload; verify normal and demo paths.
- [ ] **IR-10.03** — Preserve deposit proof, manual verification, receipt and pending/rejected status flows.
- [ ] **IR-10.04** — Guide withdrawal using owned verified bank, amount review, holds and approval status.
- [ ] **IR-10.05** — Retain exact ledger display, statement exports, pagination and idempotent funding/withdrawal recovery.
- [ ] **IR-10.06** — Test failed uploads, interrupted requests, repeated command, restricted withdrawal, held balance and session isolation.

## IR-11 — Inbox and activity

- [ ] **IR-11.01** — Simplify notification inbox with unread status and relevant categories.
- [ ] **IR-11.02** — Preserve server ownership, pagination, read/unread and notification preferences.
- [ ] **IR-11.03** — Route notification targets with safe fallback and auth checks.
- [ ] **IR-11.04** — Display activity details with accurate event status, dates and receipts, without invented projections.
- [ ] **IR-11.05** — Ensure notification and recent activity refresh handling does not leak previous-session content.
- [ ] **IR-11.06** — Test empty/unread/expired/deleted/invalid/deep-link and multi-account inbox isolation.

## IR-12 — Account, legal and support

- [ ] **IR-12.01** — Consolidate profile and settings into clear sections with existing routes accessible.
- [ ] **IR-12.02** — Preserve profile edit validation and sensitive identity fields, bank account ownership and review.
- [ ] **IR-12.03** — Provide verified document, receipts, agreement and legal/privacy links.
- [ ] **IR-12.04** — Keep accessibility of support, preferences, locale, theme, security and logout.
- [ ] **IR-12.05** — Retain session fencing, restrictions and authoritative field permissions; redact personal data in screenshots.
- [ ] **IR-12.06** — Test settings changes, theme persistence, legal access, invalid fields, logout and cross-session recovery.

## IR-13 — Equity and shareholder views

- [ ] **IR-13.01** — Map existing equity and shareholder logical screens and access rules before visual changes.
- [ ] **IR-13.02** — Simplify equity overview with authority-backed holdings, rights, records and status.
- [ ] **IR-13.03** — Preserve exact approved shareholder transaction, settlement and eligibility rules; implement no new policy.
- [ ] **IR-13.04** — Retain documents, historical records, terms, pagination and immutable evidence.
- [ ] **IR-13.05** — Render unavailable/restricted states without unapproved projections or staff-only fallback.
- [ ] **IR-13.06** — Test entitled and non-entitled roles, empty/error states, exact-cent values and role/session isolation.

## IR-14 — Education and guidance

- [ ] **IR-14.01** — Inventory existing approved help, FAQs, glossary, risk and Sharia disclosures.
- [ ] **IR-14.02** — Use contextual progressive help rather than duplicate long-form text on Home.
- [ ] **IR-14.03** — Clarify terms such as available wallet, participation, shipment and realized returns without inventing financial rules.
- [ ] **IR-14.04** — Preserve required disclosures on the action path and legal content accessibility.
- [ ] **IR-14.05** — Review copy and translation with product/compliance owners; no unapproved claims.
- [ ] **IR-14.06** — Validate help navigation, offline/error fallback, accessibility and disclosure completeness.

## IR-15 — Demo and test data

- [ ] **IR-15.01** — Inventory current demo routes, fixtures and feature parity against normal mode.
- [ ] **IR-15.02** — Keep synthetic demo data clearly labeled and isolated from production financial commands.
- [ ] **IR-15.03** — Fix presentation parity and reproduce upload behavior against existing demo/normal contracts.
- [ ] **IR-15.04** — Ensure demo never bypasses real auth, KYC, eligibility or action gates outside its isolated fixture boundaries.
- [ ] **IR-15.05** — Capture reproducible scenario fixtures covering all major UI states without PII.
- [ ] **IR-15.06** — Test parity, mode switching, identity reset, negative commands and no staging writes.

## IR-16 — Accessibility, localization and responsive design

- [ ] **IR-16.01** — Apply WCAG AA contrast, visible focus, semantics, screen-reader reading order and accessible controls.
- [ ] **IR-16.02** — Support dynamic text scaling, keyboard traversal, touch targets and no clipped amounts.
- [ ] **IR-16.03** — Verify layout across narrow phone, typical phone, tablet and desktop widths/orientations.
- [ ] **IR-16.04** — Preserve current locale policy, translation keys, number/date/currency formats and applicable RTL layout.
- [ ] **IR-16.05** — Verify Light and Dark themes and system appearance; do not hardcode contrast-breaking colors.
- [ ] **IR-16.06** — Run accessibility checks and manual VoiceOver/TalkBack/keyboard review with evidence.

## IR-17 — Motion, performance and resilience

- [ ] **IR-17.01** — Use restrained entrance, selection and successful-state illustrations; avoid continuous decorative motion.
- [ ] **IR-17.02** — Honor reduced-motion preference and provide equivalent static states without autoplay dependency.
- [ ] **IR-17.03** — Optimize individual asset formats, decode sizes, caching and lazy loading; record size baseline.
- [ ] **IR-17.04** — Measure frame/render performance on representative devices and browser; fix regressions.
- [ ] **IR-17.05** — Use stable skeleton/empty/error/retry components, preserve cancellation and stale-response guards.
- [ ] **IR-17.06** — Retest offline/reconnect, slow network, repeated taps, low-memory rendering and first-load experience.

## IR-18 — Integration and acceptance

- [ ] **IR-18.01** — Reconcile all 108 tasks with 71 screens, 18 INV parents, 134 findings and retained residuals.
- [ ] **IR-18.02** — Execute exact-head Flutter analysis, lockfile, tests, builds and applicable mandatory API/DB/security/financial CI.
- [ ] **IR-18.03** — Follow approved consolidated browser policy, but obtain responsive browser evidence and real-device acceptance before release.
- [ ] **IR-18.04** — Perform product, design, compliance and accessibility signoffs; record owners, evidence and exceptions.
- [ ] **IR-18.05** — Obtain explicit staging UAT approval and run only authorized scenarios; preserve closed financial gates.
- [ ] **IR-18.06** — Publish final exact-head handoff with unresolved blockers, rollback/release plan and separate merge/deployment authorization.


## IR-P — Parallel development coordination (10 additional tasks)

No original task is removed, replaced or renumbered. IR-18.01 retains its original 108-task obligation and additionally reconciles all 10 IR-P IDs before final handoff. Coordination tasks are planned and unchecked; publication of this plan is not evidence of operational execution.

- [ ] **IR-P01** — Define the dependency graph and actual task ledger for all 108 original IDs: required predecessors, authoritative inputs, affected paths, acceptance tests, owner and blockers; distinguish hard execution gates from optional sequencing. **Owner:** Foundation / integration. **Dependency/checkpoint:** C0; after IR-01.01, feeds IR-01.06. **Closure evidence:** Verified mapping of all 108 IDs and no unresolved graph cycles; explicit residual/producer owner.
- [ ] **IR-P02** — Reconcile PR #188 and overlapping #193/#204/#211 and merged #210 per file and test; record reuse, adaptation, already present, conflict or genuine dependency against current manual-test/main. **Owner:** Foundation / integration. **Dependency/checkpoint:** C0; overlaps IR-01.02–.04. **Closure evidence:** Pinned SHAs, write sets and reusable-source disposition; no branch edits or duplicate implementation.
- [ ] **IR-P03** — Establish isolated planned child branches/worktrees and draft integration target; record common base, owner, scope and safe integration protocol. **Owner:** Integration. **Dependency/checkpoint:** After C0; before child implementation. **Closure evidence:** Branch names, actual SHAs, disjoint scopes, draft target and expected-head protection recorded; no unauthorized merge.
- [ ] **IR-P04** — Assign a single writer per shared file and feature-local write sets; refresh overlap inventory before edits and integration; document review and handoffs. **Owner:** Integration / stream leads. **Dependency/checkpoint:** C0 then ongoing, before parallel edits. **Closure evidence:** Named owners, verified current intersections and no competing shared-file writes.
- [ ] **IR-P05** — Freeze initial shared component, asset, localization, routing, financial presentation, demo and fixture interfaces; capture change-control rules and owner-reviewed pilot boundary. **Owner:** Foundation + integration. **Dependency/checkpoint:** C1; after IR-02/03 applicable contracts. **Closure evidence:** Versioned shared interfaces, non-regression evidence and clear joint freeze; pilot allowed only after C1.
- [ ] **IR-P06** — Run checkpoint-based integration of Home/Details then A–D independently; enforce owner pilot review before broad visual rollout and serialized conflict resolution. **Owner:** Integration. **Dependency/checkpoint:** C2–C4; requires IR-P03–05 and applicable scoped tests. **Closure evidence:** Actual implemented pilot approval and per-increment exact-head acceptance records; no forced updates.
- [ ] **IR-P07** — Establish common normal/demo fixture and screenshot conventions, shared presentation parity, accessible states and isolation regressions for each stream. **Owner:** Quality + feature owners. **Dependency/checkpoint:** C1; continues through C4. **Closure evidence:** Reusable deterministic fixtures, per-screen test and capture matrix with exact SHA, theme, locale, route, viewport and mode.
- [ ] **IR-P08** — Monitor concurrent PR/branch changes; recheck main/target, dependencies and intersections before every integration; coordinate producer or interface changes. **Owner:** Integration / stream leads. **Dependency/checkpoint:** C0 onward. **Closure evidence:** Current overlap ledger, accepted handoffs and protected source/test preservation.
- [ ] **IR-P09** — Verify intermediate integration engineering evidence and CI applicability, actual baseline failures and platform rotation; run affected combined regressions before accepting a checkpoint. **Owner:** Integration / quality. **Dependency/checkpoint:** C0 baseline, then C2–C4. **Closure evidence:** Exact-head selected/deferred job IDs, executed results and failure classification; no bypass or unverified acceptance.
- [ ] **IR-P10** — Maintain consolidated implementation and acceptance tracker across all 118 IDs plus 71 screens, 18 parents, 134 findings and residuals; publish final checkpoint, unresolved blockers and merge/UAT boundaries. **Owner:** Integration. **Dependency/checkpoint:** Ongoing; C5 final with IR-18. **Closure evidence:** Complete traceability, owner/evidence links and unresolved scope kept open; separate approval for staging, readiness, merge or release.

### Execution and acceptance rules for every group

- Apply the dependency ledger and checkpoint gates in the implementation plan; no broad visual rollout before owner review of actual Home and Opportunity Details.
- Each feature owner implements and tests both authenticated normal and Demo Mode using shared presentation components and isolated authoritative/synthetic adapters; IR-15 coordinates shared infrastructure and final parity. IR-16 and IR-17 apply continuously.
- Record task owner, predecessor IDs, current target/source SHA, allowed paths, producer contract, implementation/reuse disposition, normal/demo test names/results, CI selected/deferred platforms and exact run/job IDs, screenshots where applicable, and retained blockers. No invented closure from documentation alone.
- C5 acceptance follows CI Policy V2 and separate release/merge/UAT authorization; no skip CI, force updates, staging writes, live migration, deployment or financial activation.
