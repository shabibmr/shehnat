# Instant demo in the Investor app (POL-16)

## Decision being implemented

`docs/production/OWNER_DECISIONS_20261216.md` #26, amended 2026-12-16: an instant demo started from the sign-in screen, with pretend money, never touching real accounts, resetting daily, on phone and web. #01: remove the standalone `production/investor_demo/`.

## Approach: run the demo inside the app, with no server

`ShehnatInvestorApp` already accepts `sessionRepository`, `pendingStore` and `createClient`, and `ApiClient` accepts an `http.Client`. The demo supplies all of these:

- a session repository that returns a fixed fictional investor, without Firebase;
- an `http.Client` that answers `/api/v1/...` from memory;
- in-memory stores instead of secure storage.

The real screens, blocs and parsers run unchanged. No request leaves the device.

**Backend: no change.** Why not demo accounts on the server:

- Every customer route needs a verified Firebase identity and a `users` row (`backend/src/auth.ts`). There is no demo concept anywhere.
- "Never touches real accounts" would then depend on filtering in every query, command and staff screen.
- A daily reset would mean deleting ledger and audit rows, which the design protects against change.

**Cost of this approach:** the fake server is a second description of the API and can drift from the real one. Tasks 2 and 6 guard against that. The demo does not prove that the backend works.

## Assumptions to confirm

1. "Resets daily" means at midnight UAE time (UTC+4).
2. Within a day, practice state survives closing the app or refreshing the page.
3. The demo investor is already KYC-approved and equity-eligible, so every screen is reachable.
4. Investor app only. Deal Broker and Admin have no demo.
5. Outcomes are scripted sample data. The demo does not recalculate settlement rules.

## Tasks, in order

The uncommitted sign-in rework in `auth_pages.dart` must be committed first; task 5 builds on it.

Paths are under `production/investor/`.

### 1. Make the remaining storage and file access replaceable

- `features/withdrawal/presentation/withdrawal_page.dart` creates `SecureWithdrawalStore` itself. Read `WithdrawalStore` from a provider instead.
- KYC, top-up proof, bank proof and statement export call `file_selector` directly. Put one small file-access interface in front, so the demo can hand back a built-in sample document and never open the user's files.
- Check `participation/contribution_lock_web.dart` uses account-scoped keys, so demo and real locks cannot collide.

Verify: existing `flutter test` passes, with no behaviour change for real users.

### 2. Capture sample data from a real backend

- Run the backend on a disposable local database, seed one fictional investor with shipments in each stage, and save the responses as `lib/demo/fixtures/`.
- Include one open shipment to invest in, one running, one settled with profit and one with a loss.

Verify: every fixture parses with the app's `fromJson` models.

### 3. Build the fake server and practice state

- New `lib/demo/`: `demo_backend.dart` (the `http.Client`), `demo_state.dart`, `demo_session_repository.dart`, `demo_stores.dart`.
- Cover every route in `api/api_client.dart` and `api/endpoints.dart`. An unknown route returns 404.
- Commands that change state: invest, add funds, upload proof, add, set default and remove bank account, withdraw, mark notification read, change display name.
- After an investment: wallet, transactions, portfolio and shipment funding agree. Money is integer cents.
- "Add funds" credits after a labelled simulated approval.
- The statement download sends the `x-statement-sha256` header the client requires.

Verify: one test per route; one journey test (invest, then check wallet, history and portfolio); repeating an idempotency key does not charge twice.

### 4. Daily reset

- Save practice state on the device with its UAE date. On start or resume, if the date changed, discard it.
- Add "Reset demo" and "Exit demo".

Verify: tests with an injected clock either side of midnight UTC+4.

### 5. Entry and labelling

- "Try the demo" button on the welcome screen (`screens/auth_pages.dart`), shown only when signed out.
- A root widget in `main.dart` swaps the whole app between real and demo. Do not nest a second router.
- The demo must start when Firebase is not configured or the network is down.
- A permanent "Demo — pretend money" banner on every screen.
- New text goes in `l10n/investor_strings.dart`.

Verify: widget test from button to home and back to sign-in; `no_hardcoded_strings_test` passes.

### 6. Isolation and drift guards

- Test that a full demo journey makes no real network call and writes nothing to the real secure-storage keys.
- `lib/demo/` must not import Firebase or create a default `http.Client`.
- When a route is added to `InvestorApi` without a demo answer, a test fails.
- Refresh fixtures (task 2) whenever an API response shape changes.

Verify: these tests run in the existing Investor CI workflow.

### 7. Remove the old demo and update records

- Delete `production/investor_demo/` and `.github/workflows/investor-demo.yml`.
- Update `GAP-082` in `docs/FINDINGS_REGISTER.md`, batch 11 in `COMPLETION_PLAN.md`, and add `lib/demo/` notes to the README.

Verify: `rg investor_demo` finds only history.

### 8. Acceptance

- Web: browser run of the journey, with the network log showing only static files.
- Android and iOS: the same journey on a device or simulator, including in airplane mode, then relaunch on the next day.
