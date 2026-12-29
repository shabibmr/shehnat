# Single-container, single-product Listings and route-based Step auto-fill

Status: accepted
Date: 2026-12-29

## Decision

1. **One Container and One Product per Listing:** Every Listing finances strictly **one physical container** (`1 Listing = 1 Shipment`) carrying **one Product**. Multi-container trade contracts are posted as separate Listings so each container is priced, funded, tracked, and settled independently (eliminating per-shipment start-day offsets, "least-advanced shipment" stage aggregation, and cross-shipment sale-proceeds reallocation).
2. **Complete Export Product & Container Model:** When preparing a Listing, the Deal Broker inputs the structured Product and Container specification:
   - `Product name`, `Category`, `HS code`, and `Grade / specification`
   - `Quantity`, `Unit of measure`, and `Packaging`
   - `Container type` (`20ft Dry`, `40ft Dry`, `40ft High Cube`, `20ft Reefer`, `40ft Reefer`) and `Temperature / handling`
   - `Incoterm` (`FOB`, `CIF`, `CFR`, `EXW`, `DAP`, `DDP`), `Port of loading`, `Port of discharge`, and `Required certificates`
   - `Cost of goods` and `Expected sale price` (with unit purchase price and unit sale price automatically derived for reviewer market-price checks and investor transparency)
3. **Two-Tier Step Plan Auto-Fill with Full Draft Editability:**
   - **Route + Category History Match:** If any prior platform-wide approved or settled Listing moved the same `(Category, Origin country, Destination country)`, the Draft's Step plan is automatically populated from the latest matching Listing—including step names, owners, stage tags, required document codes, planned durations, and reference Step costs as editable defaults (without exposing private counterparty identities).
   - **Default Export Fallback:** If no historical route match exists, the Step plan pre-fills from the **"Usual Steps for Export of Products"** template.
   - **Unpinned Broker Modification:** Template steps are not locked ("pinned") in Draft. The Deal Broker may freely edit names, durations, costs, owners, and add, remove, or reorder steps, subject to the invariant that **Stages `1` through `5` each retain at least one tagged Step** and final reviewer approval.

## Consequences

- Existing `1:N` database tables (`shipments`, `shipment_items`) and Flutter `shipment_plan_editor.dart` template-pinning checks will be constrained/simplified to `1:1:1` with structured product/container columns and route-history step lookup in follow-up backend/database/client migrations.
