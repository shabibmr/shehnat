# Read-only encrypted evidence inventory

Operator-only diagnostic for uncertain Step/expense upload commits. It compares a single explicitly supplied encrypted evidence directory against all matching document_versions storage references, before and after inventory. It does not read file contents, decrypt objects, use API credentials, alter tables, unlink files, or establish that an unmatched object is an orphan.

Run only after independent operator authorization and confirmation that the chosen directory and database refer to the same environment. Use a dedicated read-only operator connection with complete document-version metadata visibility (RLS filtering must fail rather than silently omit references). Supply EVIDENCE_AUDIT_DATABASE_URL securely in the process environment; never paste credentials into logs or reports.

From production/backend:
```sh
node scripts/evidence-inventory.mjs --storage-dir /absolute/approved/evidence/directory --min-age-hours 24
```

The report returns counts and SHA-256 fingerprints of unmatched storage-key candidates, not raw storage keys or plaintext. A minimum 24-hour grace period and two database reads reduce, but cannot eliminate, concurrent upload races. The directory is not a complete inventory of every volume; a missing reference in this directory is not proof of data loss. The script fails on incomplete reference/directory scans, skips nonregular entries, and never offers an apply/delete option. Candidate disposition still requires independent review of upload logs, database receipts, other storage consumers and environment/volume coverage, with a fresh inventory. Do not delete or quarantine based solely on this report. Production scanner, database-access and actual operator acceptance remain separate.

## Follow-up review of prior candidate fingerprints

After independently confirming the same approved environment, directory and reference visibility, run a fresh inventory with one or more `--review-fingerprint` arguments copied from an earlier report (maximum 1,000 distinct lowercase SHA-256 fingerprints). Do not supply storage keys.

```sh
node scripts/evidence-inventory.mjs --storage-dir /absolute/approved/evidence/directory --min-age-hours 24 --review-fingerprint <prior-candidate-fingerprint>
```

Each requested fingerprint is classified against the fresh scan:

- `reference-observed`: a matching reference was observed in at least one database snapshot. The report separately records before/after observations and directory presence; retain the object and investigate any discrepancy.
- `unmatched-candidate`: an old matching regular file was observed without a matching reference in either snapshot; still a candidate only.
- `within-grace-period`: an unmatched matching file was observed but is not old enough for candidate review.
- `not-observed-in-scope`: neither the selected directory scan nor either reference snapshot observed a matching fingerprint; this is not proof of deletion or global absence.

This is a read-only repeat-review aid, not a disposition workflow, approval receipt or deletion authorization. Scope equivalence, independent reviewer identity, retention policy, upload log correlation, multi-volume coverage, and any authorized disposition remain separate. No raw storage keys, content, credentials or apply/delete command are emitted.
