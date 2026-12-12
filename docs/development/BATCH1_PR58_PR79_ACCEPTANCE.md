# Batch 1 integration candidate — 2026-12-12

Base: GitLab merge-ref 79 `65814e4958e027272c9c32b1e21f555741cdcfdc` (parents main `71dd63ed7dc023f8812b4abf0a9a969e143cafb5`, MR79 `7e1009d0fc59d814c1c5988cf101e386e6ff72e5`). MR58 source: `9799d64e0ea3ea6cd2f17f488fa8ccb62f8198d8`.

Applied all 15 MR58 changed paths to the MR79 merge-ref. Two overlapping source files reconciled explicitly: app.ts retains MR79 request IDs and settings schemas plus MR58 amendment registration; sales.ts retains MR79 response contracts plus MR58 amendment/incident evidence kinds. The MR58 generated declaration file is carried unchanged as a historical generator baseline, **not** the combined generator output. Generate again from this combined backend and commit the exact output. Mandatory declaration drift remains enforced.

Required: exact generation, generated client adoption, contract coverage inventory review including BE20 routes, serializer, restricted HTTP and PostgreSQL regression checks, real browser suite and synthetic Chromium, financial races, no migration collision, and complete BE20 incident disposition requirements or explicit scope separation. No new CI evidence or acceptance claimed. Preserve both original branches. This is a file-level integration commit, not a merge of MR58 history. No deployment, live migration, Firebase changes or financial gates.

## Additional contract reconciliation
The three new BE20 staff commands expand the candidate inventory from 70 to 73 staff operations (85 total including three common and nine existing Admin shared routes). Authored producer-backed success schemas for those three commands and for shared proposal/report receipts, preserving SQL nulls, exact zero cents, optional replay fields and the false financial authorization flag. Added 11 serializer fixtures; not executed. Amendment read projection is not yet explicitly contracted. Generated declaration file remains stale; no inventory or drift assertion bypassed.

## Amendment read contract
Authored response schema from migration 065 amendment_read, amendment_snapshot, shipment_schedule and shipment_step_schedule. Preserves exact string costs, snapshots, nullable timestamps and review IDs, separate pagination and gate status. Added offline serialization and restricted SQL-to-HTTP equality tests. No tests run; exact generator output still required. The original 85-operation inventory excludes this additional shared history endpoint; it is explicitly registered but not counted as an existing Admin consumer.
