# ADW-052 — Supporting masters plan

Written 2027-01-02 from a source read of the `admin` branch at `d1b63d07`. **All three phases are built (2027-01-02), not deployed.** Checked locally: `database/validate.sh` on PostgreSQL 17, Admin tests, typecheck, build and API drift check, and a browser run. Deal Broker tests and analysis pass. Backend tests pass except two in `a09-scanner-execution.test.mjs`, which this work does not touch.
Task: [ADW-052](../TASKS.md): product categories, units of measurement (UOM) and ports.

## Before phase 1

| Part | State |
| --- | --- |
| Product categories | Built. Owner-only, versioned, audited (migration 045, the Masters page). A category with active products cannot be deactivated (migration 241). |
| Units | Free text: `products.unit` and `shipment_items.unit`, 1–40 characters each. |
| Ports | Nothing. No table, and no Listing, Shipment or screen field holds a port. |

## Ports: decided 2027-01-02 (owner)

Record ports on a Listing: a ports master, plus optional loading and discharge ports on the Listing, each in the Listing's origin or destination country. Units are built first.

## Phase 1 — Units

### Fields

| Field | Rule |
| --- | --- |
| `code` | `^[a-z][a-z0-9_-]{0,29}$`, unique, cannot change |
| `name` | 1–40 characters, unique ignoring case and outer spaces. This is the text copied to products and Listing lines |
| `is_active`, `version` | as on the other masters |

No unit conversions and no stock quantities.

### Rules

- Owner only, with an audit reason and a version check on edit. No delete.
- A product's unit must be an active unit. A product keeps a unit that is later deactivated until someone changes it.
- Products and Listing lines keep storing the name as text, so renaming a unit changes no saved record.
- Listing lines: the Deal Broker may pick a unit or type one, the same choice the owner made for products.

### Work

1. **Database** (`247_unit_master.sql`; the staff access plan claims 245 and 246): table `units`, `unit_read` and `unit_save` granted to `shehnat_api_staff_review`, a unit check in `product_save`, and one row for each distinct unit already on a product. Smoke test in `database/tests`. Verify: `bash database/validate.sh` on a fresh PostgreSQL 17.
2. **Backend:** `GET` and `POST /api/v1/staff/master-data/units` in `master-data.ts`, with contract and permission-matrix tests. Verify: `npm test`.
3. **Admin:** a Units page under Masters; the product form picks a unit. Verify: tests, typecheck, `gen:api:check`, browser check.

The starting list is entered by the owner. No unit list exists in the repository.

## Phase 2 — Units on Listing lines

`trade_unit_options` for the Deal Broker (`259_listing_unit_options.sql`), `GET /api/v1/meta/listing-units`, and a "Pick a unit" list beside the unit field in `shipment_plan_editor.dart`. Typed text stays allowed, so nothing checks a line's unit on save. Admin needs no change. The route moves with the other Listing routes.

## Phase 3 — Ports

Ports master: code (UN/LOCODE), name, country, active, version. Optional `loading_port_id` (origin country) and `discharge_port_id` (destination country) on the Listing plan, carried by every statement that copies it, a picker in Deal Broker and a line on the Admin review. Built as `248_listing_ports.sql`: a database check holds each port to its country; a new pick must be active, and one already on the draft stays. When the Listing routes move to a Broker backend, `GET /api/v1/meta/listing-ports` moves with them.

## Not included

Currencies (ADW-051), unit conversions, container types, deployment and live migration.
