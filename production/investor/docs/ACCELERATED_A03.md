# Accelerated A03 — Dashboard, discovery and participation

Issue #93. Independent main baseline `10363c478b0dd785a2b9127741aeb5f219bfac00`. A01 #135 remains draft at ded42856c788446510f3ef177a84a0ea74780859; A02 #138 at 9bcf634d4f736e7875bda3527da00a94cbf07b4f; backend #131 at 0e438283fa870896f2774927aba757054ed644d0. No cross-branch merges. A01 already adds strict filter response and case-insensitive duplicate validation; preserve it when integrating. A01 also modifies participation/data.dart in other sections; reconcile semantically at integration. A02 owns banking/wallet/withdrawal flows; no banking changes in A03.

## Requirement matrix — initial reconciliation, not acceptance

| ID | Existing implementation / remaining correction | Dependency | Status / evidence |
|---|---|---|---|
| B06-01 | Own portfolio summary and posted allocation pages; authoritative performance aggregate | IBD-12/13 | Partial |
| B06-02 | Gross/refund/net contributed display; not outstanding exposure | Existing read | Partial; staging |
| B06-03 | Separate loaded posted returns; no invented expected entitlement | IBD-12/13 | Partial |
| B06-04 | Snapshot-wide listing status counts; A01 adds navigation | A01 #135 | Partial; integration |
| B06-05 | Authorized expected settlement schedule unavailable; shipment duration is not settlement date | IBD-11 | Contract missing |
| B06-06 | Wallet preview, own chronological activity endpoint | Existing reads; additional event coverage | Partial |
| B06-07 | Approved period metrics/charts absent | IBD-13 | Contract/policy dependency |
| B06-08 | Existing confirmed contribution refresh; other events need coverage | A02 / existing event reads | Partial |
| B06-09 | Existing name/category; complete approved commodity/quantity fields needed | Authorized contract | Partial |
| B06-10 | Existing origin/destination/cycle; complete logistics needed | Authorized contract | Partial |
| B06-11 | Existing target/raised/remaining; verify exact allocations | Existing backend | Partial |
| B06-12 | Existing anonymous terms; additional approved risk/fee terms | POL-03/14 | Partial / blocked |
| B06-13 | Preserve anonymous counterparty data | Approved disclosure policy | Policy blocked |
| B06-14 | Secure authorized shipment document projection | IBD-26/POL-03 | Contract/policy blocked |
| B06-15 | Existing version-aware operational schedule and milestones | Additional approved projection | Partial |
| B06-16 | Global server search/filter + offset pages; invalidate malformed continuation and reject mismatched detail identity | A01 filter validation; stable snapshot contract remains open | Candidate; accelerated_a03_test.dart |
| B06-17 | Existing reviewed approved revision; no new legal wording | IBD-28/POL-03 | Policy blocked |
| B06-18 | Existing immutable review receipt; legal revision binding still absent | IBD-28 | Partial / blocked |
| B06-19 | Existing rule references; approved fee/risk/expected return disclosures pending | POL-03/14 | Policy blocked |
| B06-20 | Existing stale terms rejection; reject invalid approved listing identity at read boundary | Existing contract | Candidate; accelerated_a03_test.dart |
| B06-21 | Exact-cent limits and server authority; preserve closed gates | A02, backend acceptance | Partial |
| B06-22 | Durable same-key intent; own command outcome discovery not yet established | IBD-22/#131 | Partial |
| B06-23 | Real consolidated Chrome command-lock acceptance | Browser acceptance | Outstanding |
| B06-24 | Atomic funding and restricted HTTP race tests; fresh integrated evidence needed | Backend | Partial |
| B06-25 | Existing contribution/journal receipt; exact-head and staging evidence required | Existing command | Partial |

Initial candidate: discovery continuation FormatException clears loaded data rather than preserving an inconsistent page; retryable transport failure retains existing rows. Listing and participation reads bind requested listing ID and validate nonblank approved revision/rule and positive rule revision before use. Four new synthetic tests authored, not yet executed. No financial execution, arithmetic, contract, migration or policy change. No requirement/finding marked closed. Preserve all 134 findings, 18 parents, 71 logical screens, 25 backend residuals, original branches, browser acceptance and staging UAT. A03 exact-head engineering acceptance pending. Canonical completion/finding/release records and A01's logical-screen mapping must be reconciled after evidence, not overwritten from another open branch.

Commit: initial A03 implementation commit (see PR head); CI evidence pending. Further work: verify actual dashboard totals/activity and disclosure contracts, strengthen supported read and participation recovery paths, record fresh test and workflow evidence.
