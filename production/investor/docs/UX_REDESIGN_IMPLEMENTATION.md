# Investor user-centric experience implementation

Design baseline: manual-test b47e1b5668fae603325da109dc0b9503099ec044. Scope: frontend only.
The original 71 logical screens, 18 INV parent tasks and 134 findings remain canonical in the existing navigation specification, TASKS.md, LOGICAL_SCREEN_RECONCILIATION.md, B12_SCREEN_AUDIT.md and FINDINGS_REGISTER.md. This tracker adds UX work and does not change their dispositions. Original logo, API contracts, migrations, financial rules, authorization and deployment gates remain unchanged.

## UX-01 — Product personality and design principles

| ID | Implementation evidence | Acceptance remaining |
| --- | --- | --- |
| UX-01-01 | InvestorStrings welcome copy, capital-loss warning and trade journey language | Product/compliance copy review; Arabic review |
| UX-01-02 | Preserve original trackers; scope and group register below | Reconcile latest integrated main at final gate; individual screen acceptance |
| UX-01-03 | CompanionStatus and localized account/status messaging, existing receipt and recovery semantics retained | Exact-head tests, device review |
| UX-01-04 | Current-account greeting and deterministic verification guidance in Home; contributions after refunds and reserved withdrawal wording | Home persona and full responsive acceptance in UX-06 |
| UX-01-05 | Regression tests for identity, status, capital risk and compact text; visual protocol below | CI, screenshots, compliance/design acceptance |

All five tasks have implementation or planning evidence in this candidate; none is marked engineering-accepted. Existing routes and commands are unchanged. The existing legal agreement and authentication flow is retained. No unsupported language or feature is enabled.

## Voice and state matrix

- Personal greeting only from matching current account and owned party. Loading, unavailable and identity change must not expose previous account data.
- Verification: distinguish incomplete, pending review, correction, rejection/restriction, and approved but inactive. Existing authorization remains decisive.
- Money: contributions after refunds are not present asset value or outstanding capital; posted profit/loss only from authoritative allocations; no new financial computations.
- Request received, proof submitted, verified credit, approval and confirmed external payout are different outcomes. Keep existing receipt validation and replay handling. Unknown outcome means recover the saved command, not submit a new one.
- Trade stages must derive from recorded server information. No invented operational status, ETA or investment projection.
- Plain and respectful language; risk copy visible before participation; never suggest guaranteed returns. Preserve approved legal content and exact revision acknowledgements.
- Synthetic examples must be visibly labeled, never use real investor details, and stay separate from live data.

## Design and test protocol

Use existing Light/Mint tokens, original PNG and Dimensions geometry. Transparent illustration backgrounds; all large art alpha-transparent. Right-align financial figures with tabular numerals; use balanced logical start/end groups, wrapping at narrow widths/200% text. One dominant action, no gamification, no decorative financial charts. Record exact revision, fixture, platform, viewport, locale, theme, accessibility text scale, screenshot and reviewer. Never represent conceptual layouts or synthetic fixtures as real account evidence.

## Remaining groups

| Group | Scope | State |
| --- | --- | --- |
| UX-01 | Personality and design principles | Candidate; acceptance pending |
| UX-02 | Design system and Dimensions | Pending; coordinate shared package |
| UX-03 | Navigation and adaptive shell | Pending |
| UX-04 | Welcome and authentication | Pending; initial risk/voice copy in UX-01 |
| UX-05 | Guided verification | Pending |
| UX-06 | Personalized Home | Pending; header foundation in UX-01 |
| UX-07 | Explore | Pending |
| UX-08 | Participation review | Pending |
| UX-09 | Investment journeys | Pending |
| UX-10 | Wallet | Pending |
| UX-11 | Notifications and activity | Pending |
| UX-12 | You and local preferences | Pending |
| UX-13 | Equity | Pending |
| UX-14 | Guide and learning | Pending |
| UX-15 | Simulator and demo | Pending |
| UX-16 | Language, RTL, accessibility, appearance | Pending; Arabic approval outstanding |
| UX-17 | Motion, performance and recovery | Pending |
| UX-18 | Visual regression and usability | Pending |

Execute whole groups, preserve original requirements, and record source and exact CI evidence. No skipped checks count as passes. Follow AGENTS.md and CI_POLICY_V2.md; do not merge, deploy or activate gates. No staging writes.