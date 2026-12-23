# Investor Shipment Milestones — Phase 1 Architecture

**Branch:** `feat/investor-shipment-milestones`  
**Base:** `manual-test`  
**Scope:** architecture and data-contract foundation for Investor shipment milestone UI.

## Findings from the Investor application

- The Investor API client already reads listing progress from `GET /api/v1/listings/{id}/progress`, with an optional `versionId` query parameter.
- `FinancialScope.progress(listingId, versionId: ...)` owns and caches progress reads for the active financial session. Detail screens retain listing reads through `DetailReadLease`.
- `ListingProgress` parses a list of `ShipmentProgress` records. Each shipment currently contains `number`, `name`, `plannedStartDays`, `stage`, and a list of `ShipmentMilestone` records.
- The currently parsed milestone contract is deliberately small: `stage: int` and `recordedAt: String`. It does not currently expose a milestone code/title, description, explicit status, expected timestamp, exception reason, or shipment identifier.
- Shipment collection information is a separate `ShipmentCollection` projection. Its own comments and validation explicitly distinguish shipment-wide collection closure from investor settlement.
- Investor-specific posted financial returns are read separately through the posted-returns APIs and models.
- Portfolio holdings carry a listing revision identifier. Progress reads should continue to use that version identifier so historical holdings are not silently displayed against a different approved revision.

## Phase 1 architecture decisions

1. **Reuse the existing progress read.** Do not add a second client/API path for shipment progress.
2. **Preserve shipment identity and multiplicity.** Render each `ShipmentProgress` returned for the listing; do not create one shipment row per investor holding.
3. **Keep revision scoping.** Pass the holding's `versionId` through the existing `FinancialScope.progress` call.
4. **Do not fabricate lifecycle events.** Only render milestone stages and timestamps supplied by the API. Do not infer missing dates, descriptions, or completion events.
5. **Keep financial settlement independent.** Shipment delivery/progress and shipment collection are not proof that an investor's financial return has been posted. Continue to use posted-return records for investor settlement.
6. **No geographic tracking.** The feature is milestone/status history only; no GPS, vessel maps, live coordinates, or location tracking.
7. **Preserve existing access boundaries.** Continue using the authenticated account's `FinancialScope`, current-session checks, and existing route/access controls.

## Current contract and UI capability

| API field | Current meaning available to the app | Safe UI use |
| --- | --- | --- |
| `shipments[].number` | Shipment sequence number | Shipment heading/identifier |
| `shipments[].name` | Shipment display name | Shipment heading |
| `shipments[].stage` | Current numeric stage | Stage/progress indicator after canonical stage mapping is verified |
| `shipments[].plannedStartDays` | Planned start offset in days | Schedule context only; not an actual event date |
| `shipments[].milestones[].stage` | Recorded milestone stage | Timeline event after canonical stage mapping is verified |
| `shipments[].milestones[].recordedAt` | Timestamp recorded for that stage | Display the actual recorded date/time |
| `shipments[].collection` | Optional collection projection | Separate shipment collection section; never label as investor settlement |

## Dependencies / open contract checks

- Verify the authoritative backend stage enumeration and ordering before presenting user-facing milestone labels. Do not assume integer values map to a guessed sequence.
- Verify whether milestone arrays are guaranteed chronological and whether repeated stage values are valid. Sort only if the backend contract explicitly permits it; otherwise preserve API order.
- Confirm timestamp timezone/format guarantees for `recordedAt` before adding strict parsing or date formatting behavior.
- The current client model cannot represent delayed, blocked, or skipped milestone reasons. Those states require explicit backend contract fields before they can be shown accurately.
- If the product requires milestone descriptions, expected dates, exception reasons, or stable milestone IDs, define and version the backend contract first; do not synthesize these in Flutter.

## Phase 1 exit criteria

- Existing API, model, and session-scoped read ownership are documented.
- Shipment progress, collection, and investor financial settlement are explicitly separated.
- Revision-scoped reads and account isolation remain mandatory.
- UI implementation can proceed using only the current response contract, with stage labels gated on backend enumeration verification.
- Any richer status/exception presentation is tracked as a backend contract dependency rather than mocked data.
