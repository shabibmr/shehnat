# Investor Batch 04 — Bank accounts (Issue #93)

Candidate baseline: `e3997b74bbb9464411ece968c0472f677f21222c` (merged PR #104). This is a read-only engineering increment, not complete bank onboarding or verification.

## Reconciliation

Migration 070 and `wallet.ts` expose owned, active, verified, country-eligible bank options with masked suffix, version and default flag; the reviewed request rechecks bank ownership, version and eligibility, and preserves the independent withdrawal gate and replay contract. The options endpoint is capped at 100 and does not accept a cursor or offset. No bank write or complete register contract is provided by this endpoint. Retained `codex/inv-13-withdrawal-requests`, `codex/investor-registration`, `integration/investor-reconciliation` and `codex/be-14-withdrawal-management` are ancestors of the baseline; no wholesale branch merge. Admin #100 remains separate.

| Task | Candidate status | Evidence / remaining requirement |
|---|---|---|
| B04-01 | Candidate partial | Profile navigation and read-only eligible bank screen, approved investor access only. Full register still needed. |
| B04-02 | Blocked | Authorized creation contract, sensitive data policy and POL-06. |
| B04-03 | Blocked | Approved capture fields and storage contract. |
| B04-04 | Blocked | Approved account/IBAN/SWIFT fields and protection. |
| B04-05 | Blocked | Country-specific rules under POL-06; existing withdrawal country restrictions retained. |
| B04-06 | Blocked | Approved ownership verification method and evidence. |
| B04-07 | Blocked | Bank-specific authorized upload, scanning, retention and evidence policy. |
| B04-08 | Partial | Existing default flag displayed, no default mutation or policy inferred. |
| B04-09 | Blocked | Versioned controlled replacement/deactivation and invalidation policy. |
| B04-10 | Blocked | Approved independent bank review and actor authorization. |
| B04-11 | Partial | Eligible verified read only; full status and review history absent. |
| B04-12 | Blocked | Approved rejection, return and correction transitions. |
| B04-13 | Partial | Existing 100-record cap disclosed; real pagination needs restricted backend contract, coordinated additive migration and exact API generation. |
| B04-14 | Partial | Existing version-pinned withdrawal selection preserved; registration and funding dependencies remain. |

Audit IDs DEF-11, GAP-015 and GAP-052–056 are retained; B03-13 remains blocked. No financial commands, raw beneficiary fields, migrations, backend, API schema or policy changes. POL-01–03, POL-06 and all unresolved policies retained, as are 134 findings and 25 backend residuals. Candidate tests cover masked/default presentation with disabled withdrawal gate, failure clearing, pending-access denial and navigation. Exact-head CI, mandatory consolidated browser acceptance and staging UAT remain required.
