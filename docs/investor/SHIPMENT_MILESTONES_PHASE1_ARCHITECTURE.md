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
| `shipments[].stage` | Current numeric stage | Stage/progress indicator (mapping below) |
| `shipments[].plannedStartDays` | Planned start offset in days | Schedule context only; not an actual event date |
| `shipments[].milestones[].stage` | Recorded milestone stage | Timeline event (mapping below) |
| `shipments[].milestones[].recordedAt` | Timestamp recorded for that stage | Display the actual recorded date/time |
| `shipments[].collection` | Optional collection projection | Separate shipment collection section; never label as investor settlement |

## Verified stage contract

Verified from source on this branch. Paths are under `database/` unless stated otherwise.

### Stage definitions

The master rows are seeded at `seeds/004_trade_management.sql:3-4`; `migrations/005_trade_management.sql:108-112` limits `stage_no` to 0..6 and line 347 makes the rows immutable.

| Stage | Code | Seed name | App label (`homeStage`, `production/investor/lib/l10n/investor_strings.dart:558-567`) |
| --- | --- | --- | --- |
| 0 | `funding_open` | Funding open | Funding open |
| 1 | `goods_purchased` | Goods purchased | Goods purchased |
| 2 | `loaded` | Loaded at port | Loaded (differs) |
| 3 | `at_sea` | At sea | At sea |
| 4 | `customs_cleared` | Customs cleared | Customs cleared |
| 5 | `goods_sold` | Goods sold | Goods sold |
| 6 | `profit_paid` | Profit paid out | Settled (differs) |

The response carries numbers only, so the labels are client copy.

### Current stage and milestone producers

`shipments[].stage` is computed at read time by the `shipment_progress` view (`migrations/209_settlement_v11_atomic_execution.sql:330-334`): 6 after a posted v11 settlement, else 5 after an executed zero write-off, else the highest of 1..5 whose stages are all tagged and complete (a `skipped` step counts as complete), else 0.

Milestones are rows of `shipment_stage_history` (`migrations/005_trade_management.sql:115-121`). Writers:

| Producer | Writes | Source |
| --- | --- | --- |
| Shipment activation (`shipment_execute`) | 0 | `migrations/149_shipment_step_evidence_and_assignees.sql:145` |
| Step start, complete or verify (`shipment_execute`) | every stage 1..current | same file, lines 169-170 |
| Applied amendment | every stage 1..current | `migrations/065_shipment_amendments.sql:327-331` |
| Zero write-off | 5 only | same file, line 596 |
| v11 general settlement | 6 only | `migrations/209_settlement_v11_atomic_execution.sql:468-469` |

Deal Broker (`production/deal_broker/lib/features/operations/data/shipment_repository.dart:125`) and Admin (`production/admin/src/api/operations.ts:94`) produce events only through `POST /api/v1/shipments/{id}/execution` (`production/backend/src/shipment-execution.ts:12`). Amendments and write-off go through `production/backend/src/amendments.ts:40-44`. Neither app writes history itself. No `production/backend/src` caller of `execute_v11_general_settlement` was found, and migration 209 revokes it from the API role and no migration grants it, so stage 6 has no producer reachable through the API today.

### Read guarantees

The endpoint (`production/backend/src/investor-read.ts:314-317`) calls `investor_listing_progress` (`migrations/065_shipment_amendments.sql:638-648`) or, with `versionId`, `investor_holding_progress` (`migrations/143_investor_core_read_models.sql:4-14`).

- **Order:** milestones are `ORDER BY st.stage_no`, shipments `ORDER BY sh.shipment_number` (065:648, 143:14). This is stage order, not an ordering by time.
- **Repeats:** impossible. `UNIQUE(shipment_id,stage_id)` (005:120), inserts use `ON CONFLICT DO NOTHING`, and history rows cannot be updated or deleted (005:235).
- **Skips:** possible. A zero write-off records 5 without the stages before it.
- **`recordedAt`:** the history row's `created_at timestamptz NOT NULL DEFAULT now()` (005:119). It is the time the row was recorded, not when the physical event happened; stages backfilled by one command share one value. JSON output is ISO 8601 with a numeric offset and up to microseconds. The functions do not set `TimeZone`, so the offset follows the database session and is not guaranteed to be UTC (checked on a disposable PostgreSQL 18: `+00:00` under UTC, `+05:30` under Asia/Kolkata).
- **Stage without a milestone:** expected for stage 0 before activation (empty array). For other stages the current writers insert the row in the same command, but no general database constraint requires it (the only check found is for stage 6 at v11 settlement, 209 `check_v11_execution_commit`). The client must not assume a match.

## Timeline rules

- Render every returned milestone in server order. Do not sort, deduplicate, or fill gaps.
- A repeated stage would be a contract violation; keep both recorded entries and mark only the last one matching `shipment.stage` as current.
- When no milestone matches `shipment.stage` (including an empty array), show the current status separately from the timeline, with no date and no timeline marker.
- Show an unknown stage by number.
- Stage 5 is also reached by a write-off. When `collection.collectionStatus` is `written_off`, stage 5 must not be presented as a sale.
- Stage, sale collection, settlement and posted returns are separate facts; none implies another.

Both pages apply the write-off rule. A written-off shipment's stage 5 is labelled "Written off". The listing stage reads "Written off" when every shipment is written off and "Partly written off" when only some are. A holding record has no collection data. At stage 5 the portfolio card therefore reads "Sold or written off" and makes no request; the holding page reads that revision's progress and names no stage until it answers.

## Screens and presentation

- One shared `ShipmentMilestoneTimeline` renders milestones on the opportunity page (inside the operational plan) and the holding detail page.
- The holding page reads progress for the route `versionId`, or else the loaded holding's revision. Until the holding loads, or if it fails, the "Shipment progress" heading and content are not shown.
- Stages are named with `homeStage`, not shown as numbers.
- The connector stretches with wrapped or scaled text. Each event is one semantics node; only the current one is announced as current.
- The app ships a light theme only. The widget takes all colours from the theme's `ColorScheme`; a widget test covers a dark `ThemeData`.
- PR #212 (illustrated redesign) contains documents and an image asset only, so there is no screen or widget overlap.

## Dependencies

Backend fields that do not exist in the response today. Do not synthesize them in Flutter.

- Actual event time (distinct from recording time).
- A reason or outcome on a milestone, so a written-off stage 5 can be told apart from a sale without relying on `collection`.
- Delayed, blocked or skipped status and reasons.
- Expected per-milestone dates, descriptions, stable milestone IDs and a shipment ID.

## Phase 1 exit criteria

- Existing API, model, and session-scoped read ownership are documented.
- Shipment progress, collection, and investor financial settlement are explicitly separated.
- Revision-scoped reads and account isolation remain mandatory.
- UI implementation can proceed using only the current response contract, with the stage mapping verified above.
- Any richer status/exception presentation is tracked as a backend contract dependency rather than mocked data.
