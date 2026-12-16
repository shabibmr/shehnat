# Group 02 — STG-02 staging history checkpoint

Read-only observation at 2026-12-12 19:30:38.870027+00; repository baseline `f8440d2727b7d5c5c91d07f505cf2d33914dc37e`. The [evidence JSON](GROUP-02-MIGRATION-HISTORY.json) records full filenames, timestamped Supabase receipt identities, SHA-256 of stored SQL and exact Git blob identity comparisons, plus the 76 unmatched subsequent repository files. No raw operator SQL or credentials are stored.

- PostgreSQL 17.12; 51 Supabase receipts: 39 numbered migrations (001–039), one PG17 bootstrap, eleven seed/operator records. All 39 numbered receipts store one SQL element whose computed Git blob SHA-1 matches the exact repository blob. The corresponding stored SHA-256 therefore identifies that matching source content. This proves documentary SQL identity, not current schema integrity.
- 116 repository migrations through 145. 76 full filenames after 039 have no numbered receipt; do not infer schema absence solely from absent receipts. Both historical 052 filenames are retained separately. The repository has no 080 file; 144 is the current catalogue identity.
- The bootstrap receipt `20261210032208` is not byte-identical to `000_uuidv7_compat.sql`. Catalog inspection found `public.uuidv7()` returning uuid, volatile, security invoker, with search_path=pg_catalog. It uses millisecond timestamp, fixed version 7 and random UUID-derived suffix; its definition splits the suffix into two substrings and uses an OFFSET 0 subquery, unlike the repository definition. This is compatible in intent but not proof that the original bootstrap is exactly migration 000 or that every effect matches.
- The existing offline planner must refuse the missing earlier identity. Do not invent a 000 checksum receipt, edit or replay 000, suppress the planner error, or apply any later migration. Obtain independently reviewed bootstrap source/side-effect mapping and operator-approved reconciliation evidence, then validate a staging-equivalent disposable upgrade; separately authorize any live action.
- The eleven other historical receipts are recorded by name and version only; their effects and provenance are not yet independently reconciled against the repo seeds/operator procedures. Never replay seed or operator records automatically.

## Reproduction (authorized operator; read only)
The following query reads only numbered and PG17-bootstrap receipt metadata. It hashes the single stored SQL element without exposing raw SQL. Compare the computed Git blob identity to the exact pinned repository tree. A multi-element record needs independent reconstruction, not an assumed newline join.

```sql
SELECT clock_timestamp() AS observed_at, version,name,cardinality(statements) AS statement_count,octet_length(statements[1]) AS bytes,encode(sha256(convert_to(statements[1],'UTF8')),'hex') AS sha256,encode(extensions.digest(convert_to('blob '||octet_length(statements[1])::text,'UTF8')||decode('00','hex')||convert_to(statements[1],'UTF8'),'sha1'),'hex') AS git_blob_sha1 FROM supabase_migrations.schema_migrations WHERE name ~ '^shehnat_[0-9]{3}_' OR name='shehnat_staging_pg17_bootstrap' ORDER BY version;
```

STG-02 remains blocked on historical bootstrap and operator/seed reconciliation. BE-26-R2 remains open. No DDL, DML, privilege changes, provider configuration, deployment or financial activation was performed.


## Group 02 — concurrent main synchronization
Main advanced to `fb53f3b7e55062322ac883d33949c2e02fb0bfa6` during Group 02; two new append-only migration files (146 and 147) increase inventory to 118, of which 78 lack matches against the previously observed staging receipts. The 39 exact numbered receipts and 000 discrepancy remain unchanged in the original snapshot; re-query immediately before any authorized migration. Preserve all concurrent backend and proxy changes, including `TRUST_PROXY_HOPS=2` and host X-Forwarded-For overwrite. The historical 039 upgrade test accepts later appended migrations, not altered historical files. Corrected generated shell quoting and added syntax check before running the upgrade suite. CI for the synchronized candidate is required; no live changes or task closure.
