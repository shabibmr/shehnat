# ADW-049 — Product master plan

Written 2027-01-02 from a source read of the `admin` branch. **Phases 1 and 2 are built (2027-01-02), not deployed.** Checked locally: `database/validate.sh` on PostgreSQL 17, Admin tests, typecheck, build and API drift check, and a browser run of add, edit, deactivate, duplicate and search against a local backend. Backend tests: 565 pass, 73 skipped, 2 fail in `a09-scanner-execution.test.mjs`, which this work does not touch. Not reviewed, not in CI, not deployed.
Task: [ADW-049](../TASKS.md). Currencies (ADW-051) are set aside for now.

## Goal

The owner can add, find, edit and deactivate products in Admin. Each product holds the reusable trade facts. Prices and counterparties stay on the Deal.

## Before phase 1

- No product table, API or screen exists.
- A Listing's product lines are free text: `shipment_items(description, quantity, unit)`.
- Product categories exist with owner-only, versioned, audited saves (migration 045, `master-data.ts`, `MasterDataEditor.tsx`). Products follow the same pattern.
- The [master data spec](../../../docs/production/specifications/master-data/FUNCTIONAL.md) still says there is no product master. Update it with this work.

## Fields

| Field | Rule | Required |
| --- | --- | --- |
| `code` | `^[a-z][a-z0-9_-]{0,29}$`, unique, cannot change after creation | Yes |
| `name` | 1–200 characters | Yes |
| `category_id` | an active product category | Yes |
| `unit` | 1–40 characters, same limit as `shipment_items.unit`. Text until the Units master exists | Yes |
| `description` | up to 2000 | No |
| `hs_code` | 6–12 digits | No |
| `grade` | grade or specification, up to 200 | No |
| `packaging` | up to 200 | No |
| `net_weight_kg` | above 0, three decimals; weight of one unit | No |
| `origin_country_id` | a country | No |
| `shelf_life_days` | 1–3650 | No |
| `storage_conditions` | up to 500 | No |
| `certificates` | up to 20 names, 100 characters each | No |
| `is_active`, `version` | as on the other masters | Yes |

Name plus grade must be unique, ignoring case and outer spaces, so one product can exist in two grades.

## Rules

- Owner only (`settings.manage` and the database owner check), like the other masters.
- Every save needs an audit reason and writes before and after to `audit_logs`.
- An edit must send the current `version`; a stale one is refused.
- No delete. Deactivate instead.
- A category with active products cannot be deactivated.

## Phase 1 — Product master

### 1. Database — `database/migrations/241_product_master.sql`

- Table `public.products` with the checks above; `REVOKE ALL FROM PUBLIC`.
- `product_read(actor, search, category_id, offset)`: 100 rows and `hasMore`; search matches code, name and HS code.
- `product_save(actor, id, version, ...fields, reason)`: create when `id` is null.
- A trigger on `product_categories` that raises `active_children` when a category with active products is deactivated. `master-data.ts` already maps that error.
- Grant execute on the two functions to `shehnat_api_staff_review`.
- Test `database/tests/241_product_master_smoke.sql`: create, edit, stale version, duplicate code, duplicate name and grade, inactive category, non-owner, direct table write refused.

Verify: `bash database/validate.sh` on a fresh disposable PostgreSQL 17.

### 2. Backend — `production/backend/src`

- `GET /api/v1/staff/master-data/products?q=&categoryId=&offset=`
- `POST /api/v1/staff/master-data/products`
- Both go in `master-data.ts`; response schemas in `admin-read-contracts.ts`.
- Errors: 400 invalid, 403 not owner, 404 missing, 409 duplicate or stale, 422 inactive category.
- Tests: add both routes to `admin-master-contracts`, `admin-contract-coverage`, `admin-iam-permission-matrix` and `restricted-admin-iam-matrix`; add behaviour cases to `master-data.test.mjs`.

Verify: `npm test` in `production/backend`.

### 3. Admin app — `production/admin/src`

- Run `npm run gen:api`, then add `products` and `saveProduct` to `api/endpoints.ts`.
- New `pages/ProductsPage.tsx` at `/masters/products`: search, category filter, paged table, add and edit form, deactivate.
- Add **Products** under Masters in `lib/adminNavigation.ts` and the route in `App.tsx`.
- Add `validProduct` to `lib/masterPolicy.ts`.
- Tests: `ProductsPage.test.tsx`, plus the navigation and policy tests.

Verify: `npm test`, `npm run typecheck`, `npm run gen:api:check`, then a browser check of add, edit, search and deactivate against a local backend.

## Phase 2 — Use products on Listings

**Decided 2027-01-02 (owner): optional pick.** The Deal Broker may pick a product from the master or type one. Choosing a product fills description and unit, which the Broker can edit. Existing drafts keep working and a new product does not wait for the owner.

Work:

1. Add nullable `shipment_items.product_id`. Keep the copied description and unit, so approved Listings do not change when a product is edited.
2. Accept `productId` in the plan schema (`listings.ts`) and save it in `trade_save_listing_plan`.
3. Carry `product_id` through every statement that copies `shipment_items`. Migrations 031, 035, 042 and 185 each list the columns, so a missed one silently drops the link. Change the latest definition of each.
4. Add a customer read of active products and a picker in `deal_broker`'s `shipment_plan_editor.dart`.
5. Show the linked product on the Admin listing review.

The `broker` branch plans to move the Listing routes to a separate server (`production/deal_broker/milestones/Tasks.md`). Agree who makes steps 2 and 4 before starting.

[ADR 0027](../../../docs/adr/0027-single-container-product-and-route-step-autofill.md) also calls for one product per Listing and more container fields. That is separate work and is not in this plan.

Built as `database/migrations/244_listing_item_product.sql`. A new pick must be an active product; a product already on the draft stays if it is later deactivated. Accepted amended terms copy the link. The Broker reads active products from `GET /api/v1/meta/listing-products`. When the Listing routes move to a Broker backend, `productId` and that route move with them.

## Not included

Units of measurement and Ports masters, Currencies, product import, product images, new prohibited-goods rules, deployment and live migration.
