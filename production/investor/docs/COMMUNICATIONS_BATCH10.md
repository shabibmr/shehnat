# Investor A06 — communications and statements checkpoint

Baseline: de7e4a5f5d3b4db04c23413bf33d9fd214f55728. Development candidate only; no engineering acceptance or staging UAT claimed.

- B10-11 / A06-01: distinguish unknown unread count from confirmed zero, including uncertain acknowledgement and failed refresh; reject invalid timestamps and duplicate/non-descending page identities. UUID continuation is not a chronological claim. Regression tests authored, not yet executed.
- B10-01–10, B10-12–14: event content, approved channel preferences, providers, templates and operational acceptance remain to be reconciled against merged backend contracts; no provider activation.
- B10-15–25: existing exact-cent wallet statement totals and current legal-document reader inspected; authoritative receipt/export, historical documents and remaining reporting requirements not closed. Preserve all original findings and dependencies.
- A06-02–15 remain open for full source and requirement reconciliation. No financial, migration, deployment or unrelated PR changes.

Checkpoint 02: corrected confirmed notification parser syntax failure (job 151349211106); dated statement pages now require authoritative totals, with regression; consent receipts reject timezone-less acceptance times. Acceptance pending. No additional closure claimed.
