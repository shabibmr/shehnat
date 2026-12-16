# Backend migration and shared-write reservation ledger

Coordinator: B01. Only B01 may update this file after initial creation. No migration IDs are assigned by this planning commit.

## Known active reservations (refresh before allocation)

| PR | Migration IDs | Status |
|---|---|---|
| #124 | 149, 150, 170 | Active at inspection |
| #121 | 184, 185 | Active at inspection |
| #131 | 198–210 | Merged immutable; not allocatable |

Earlier history and other retained branches are not independently exhausted. Deployed inventory is not verified. Before any new SQL, confirm accepted main, current open PRs, all retained branch paths, operator-provided applied names/checksums/order and dependency order. If unavailable, keep request pending, do not allocate. Do not infer free numbers from gaps.

## Requests and leases

| Request | Stream | PR/branch | Exact new migration path/ID | Exact SQL signatures and affected tables/triggers | Dependencies | Baseline | Status |
|---|---|---|---|---|---|---|---|
| None | — | — | — | — | — | — | No allocation |

| Shared path/signature | Owner / active lease | Status |
|---|---|---|
| app.ts, shared API artifacts, CI, test harness, master tracker | B01; #121/#132/#142/#143 active overlap | Locked pending coordination |
| db.ts | B01; #121/#124 active overlap | Locked |
| expenses.ts, shipment-execution.ts, step-operations.ts and expense evidence | #124 | Locked |
| listings.ts and configuration contracts | #121 | Locked |
| restricted-treasury.test.mjs and 014_treasury_execution_smoke.sql | #122 | Locked |
| restricted-waiver.test.mjs and native policy scripts | #139 | Locked |
| Shared ledger posting, bank claim and global locking primitives | B01 coordination with domain owners | Locked |

Each request must record exact file paths, SQL signature (including arg types), dependent objects and consumers, actor/permissions and test impact. B01 grants one exclusive writer at a time using a reviewed commit to this ledger; release only after integration or explicit cancellation. Revalidate on head changes. Existing PR owners are not displaced by this plan. Unlisted files/signatures default to locked. No live migrations, renumbering merged/applied identities or financial activation.
