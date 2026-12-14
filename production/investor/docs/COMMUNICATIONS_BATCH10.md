# Investor A06 — communications and statements checkpoint

Baseline: de7e4a5f5d3b4db04c23413bf33d9fd214f55728. Development candidate only; no engineering acceptance or staging UAT claimed.

- B10-11 / A06-01: distinguish unknown unread count from confirmed zero, including uncertain acknowledgement and failed refresh; reject invalid timestamps and duplicate/non-descending page identities. UUID continuation is not a chronological claim. Regression tests authored, not yet executed.
- B10-01–10, B10-12–14: event content, approved channel preferences, providers, templates and operational acceptance remain to be reconciled against merged backend contracts; no provider activation.
- B10-15–25: existing exact-cent wallet statement totals and current legal-document reader inspected; authoritative receipt/export, historical documents and remaining reporting requirements not closed. Preserve all original findings and dependencies.
- A06-02–15 remain open for full source and requirement reconciliation. No financial, migration, deployment or unrelated PR changes.

Checkpoint 02: corrected confirmed notification parser syntax failure (job 151349211106); dated statement pages now require authoritative totals, with regression; consent receipts reject timezone-less acceptance times. Acceptance pending. No additional closure claimed.

## Checkpoint 04 — requirement-level disposition (development, not acceptance)

| ID | Current scope / residual |
|---|---|
| B10-01 | Event catalogue and recipient policy POL-15 remain open. |
| B10-02 | Approved event-specific templates and publication rules unresolved. |
| B10-03 | BE-23-R1 producer coverage not accepted. |
| B10-04 | GET /api/v1/me/notifications exposes metadata only; no approved title/body. |
| B10-05 | FCM provider configuration and approval outstanding. |
| B10-06 | No accepted investor device registration/removal contract established. |
| B10-07 | Email provider consent/configuration outstanding. |
| B10-08 | No accepted preference read/write contract established. |
| B10-09 | No approved event destination in inbox projection; no arbitrary links. |
| B10-10 | BE-23-R2 delivery processing acceptance outstanding. |
| B10-11 | Inbox correctness candidate; CI pending. |
| B10-12 | Restricted worker deployment and supervision not accepted. |
| B10-13 | BE-28 operational monitoring acceptance outstanding. |
| B10-14 | Metadata-only inbox avoids provider payload; external previews not accepted. |
| B10-15 | Existing dated exact-cent summary plus missing-summary fail-closed candidate. |
| B10-16 | Existing journal detail; UUID pagination wording corrected. |
| B10-17 | No approved investor receipt issuance/download contract established. |
| B10-18 | No approved investor PDF statement contract established. |
| B10-19 | No approved investor CSV statement contract established. |
| B10-20 | Investment agreement publication and authorized retrieval not established. |
| B10-21 | Posted allocation reads exist; complete authoritative settlement statements/receipts depend on BE-30 and PR #131. |
| B10-22 | Own Equity distribution reads exist; capital statement and Treasury entitlement contract outstanding. |
| B10-23 | GET /api/v1/me/documents metadata only; owner-scoped inventory candidate, no bytes or download URL. |
| B10-24 | Consent revision/hash receipts and timestamp regression; historical legal text unavailable. |
| B10-25 | Export reconciliation cannot be accepted before authoritative export contracts. |

Document inventory: profile route, owner-scoped metadata, category filtering, possible truncation at 100, refresh and session fencing. No upload or download expansion. Preserve all policy, backend and release requirements.

Checkpoint 05: job 151351481976 strict analysis passed; 270 tests passed, 3 failed. All three document inventory tests and consent timezone regression passed. Corrected stale dated wallet fixture to provide exact authoritative totals, asserted successful continuation before waiting, and updated two confirmed stale pagination-label assertions (wallet and participation). Added document route redirect assertions. Production financial validation unchanged. Fresh CI required.
