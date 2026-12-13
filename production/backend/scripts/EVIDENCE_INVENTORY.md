# Read-only encrypted evidence inventory

Operator-only diagnostic for uncertain Step/expense upload commits. It compares a single explicitly supplied encrypted evidence directory against all matching document_versions storage references, before and after inventory. It does not read file contents, decrypt objects, use API credentials, alter tables, unlink files, or establish that an unmatched object is an orphan.

Run only after independent operator authorization and confirmation that the chosen directory and database refer to the same environment. Use a dedicated read-only operator connection with complete document-version metadata visibility (RLS filtering must fail rather than silently omit references). Supply EVIDENCE_AUDIT_DATABASE_URL securely in the process environment; never paste credentials into logs or reports.

From production/backend:
```sh
node scripts/evidence-inventory.mjs --storage-dir /absolute/approved/evidence/directory --min-age-hours 24
```

The report returns counts and SHA-256 fingerprints of unmatched storage-key candidates, not raw storage keys or plaintext. A minimum 24-hour grace period and two database reads reduce, but cannot eliminate, concurrent upload races. The directory is not a complete inventory of every volume; a missing reference in this directory is not proof of data loss. The script fails on incomplete reference/directory scans, skips nonregular entries, and never offers an apply/delete option. Candidate disposition still requires independent review of upload logs, database receipts, other storage consumers and environment/volume coverage, with a fresh inventory. Do not delete or quarantine based solely on this report. Production scanner, database-access and actual operator acceptance remain separate.
