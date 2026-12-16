# Instant demo in the Investor app (POL-16)

## Decision being implemented

`docs/production/OWNER_DECISIONS_20261216.md` #26, amended 2026-12-16: an authenticated Demo Mode offered on the first-use Home screen and via a Profile switch, with pretend money, no real financial effects, on phone and web. #01: remove the standalone `production/investor_demo/`.

Further owner answers, 2026-12-16:

- The demo investor skips KYC: the profile is already filled in and approved.
- All demo data is kept in local storage, so a page refresh or app restart continues where the user left off.
- The demo resets **only** when the user taps "Reset demo". This replaces "resets daily" in #26; the decision record must be amended (task 9).
- A mock of the backend API serves synthetic data. Every Investor feature works against it.
- New shipment deals appear at random, one every 2 minutes. Some are already open at first sign-in.
- Every deal moves by itself. Pretend other investors fill its funding. Once a deal is funded, its stage advances every 5–10 seconds until profit is paid out.
- Every shipment ends in profit.
- The demo investor starts with a USD 50,000 pretend balance and an empty portfolio.
- Calculations follow the real rules.

## Approach: run the demo inside the app, with no server

`ShehnatInvestorApp` already accepts `sessionRepository`, `pendingStore` and `createClient`, and `ApiClient` accepts an `http.Client`. The demo supplies all of these:

- a local session repository for the simulated financial context, while the outer real authenticated session remains responsible for entry, revocation and logout;
- an `http.Client` that answers every `/api/v1/...` call from a local **demo engine**;
- local stores instead of secure storage.

The real screens, blocs and parsers are reused. Demo financial API calls stay local. Authentication uses the real identity provider before entry and remains independent of the mock.

**Backend: no change.** Every customer route needs a verified Firebase identity and a `users` row. Server-side demo accounts would make "never touches real accounts" depend on filtering in every query and staff screen, and a reset would mean deleting ledger rows.

**Cost:** the mock is a second description of the API and can drift from the real one. Task 8 guards against that. The demo does not prove that the backend works.

## Rules the engine follows

All values are constants in one file, `lib/demo/demo_rules.dart`, so they can be tuned.

### Start state (first entry, or after Reset)

- Demo investor: fictional name, date of birth, nationality, residence, address, phone and email. Party `status: active`, `kyc_status: approved`, `equityEligible: true`, with permission `investment.create`.
- KYC application approved, the ID document and proof of address listed as accepted, legal consents accepted.
- One verified default bank account.
- Wallet: USD 50,000.00, posted as one "Demo opening balance" credit so the history adds up to the balance.
- Portfolio empty.
- 4 open deals at different funding levels, so some can be invested in at once.
- Read-only sample equity: holding, capital history and treasury distributions (Equity stays read-only in v1).

### Deals

- A new deal is created every 2 minutes, with random but valid values: category, origin and destination from the country list (never a blocked country), name, funding target USD 20,000–500,000, minimum investment, expected sale price 8–25% above cost, cycle days, manager capital % and pool % (40–95%, the range the rules allow).
- A random generator with a seed stored in the state, so tests are repeatable.

### Funding

- Every 5–10 seconds, pretend investors add 5–15% of the target to each open deal, never more than what remains.
- The demo user invests through the real Invest screen. Normal checks apply: minimum, the amount still open, wallet balance, idempotency key.
- A deal leaves funding when the target is reached.

### Stages

- Once funded, the deal advances one stage every 5–10 seconds through the stages in `database/seeds/004_trade_management.sql`: 1 Goods purchased, 2 Loaded at port, 3 At sea, 4 Customs cleared, 5 Goods sold, 6 Profit paid out. Each change appears in the progress screen.
- At "Goods sold" the sale price is fixed: 95–110% of the expected sale, and never at or below cost, so every deal makes a profit.
- At "Profit paid out" the deal is settled (below) and the status becomes `completed`.

### Settlement calculation

A Dart port of `calculateV11` in `production/financial-rules/calculator-v1.1.mjs`, using `BigInt` cents (a Dart `int` on web is limited to 53 bits):

- capital = all contributions: demo user, one combined "other investors" row, manager capital, treasury if any;
- gross profit = sale receipts − paid costs (paid costs = capital spent on goods and expenses);
- fee = 1% of receipts, rounded, capped at gross profit;
- manager share = net × (100% − pool %);
- pool = net − manager share, shared pro rata over capital with the same largest-remainder rule as `allocate()` in `calculator.mjs`;
- the demo user is credited with capital + share of the pool, which appears in wallet transactions, posted returns and the portfolio;
- check: payouts + manager share + fee = escrow, or the engine throws.

### Wallet

- Investing debits the wallet at once. The deal's raised amount, the portfolio and the transaction list must agree.
- **Add funds** follows the real flow: request a reference, upload proof (a built-in sample document), then a simulated approval 5–10 seconds later credits the wallet. The screen says it is simulated.
- **Withdraw** follows the real flow: the request places a hold, it is approved after 5–10 seconds, then paid. The balance moves to the hold, then out.
- **Bank accounts**: a new account is verified after 5–10 seconds. Set default and remove work.
- **Statement** download: CSV and PDF built from the transactions, with the `x-statement-sha256` header the client requires.

### Notifications

Generated by events: new deal, funding complete, every stage change on a deal the user invested in, profit credited, funds added, withdrawal paid, bank account verified. Mark as read works.

### Time and storage

- The engine has one method, `advance(now)`, that applies everything due up to `now`. While the app is open, a 1-second timer calls it. When the app starts or resumes, it catches up.
- Catch-up limit: after a long absence, at most the 10 latest missed deals are created. Each deal still passes through every stage, with no skipping.
- Storage: deals that the user never invested in and that are completed are pruned to the latest 50. Deals the user invested in are always kept. The pretend investors are stored as one combined total per deal, not one row each.
- Storage uses `shared_preferences` (browser local storage on web, platform preferences on phones) under the account-scoped prefix `shehnat.demo.v1.account.<accountId>.` for state, active-mode selection, invitation and command recovery. Unowned legacy demo state is not automatically assigned to a real account. The state is saved after every command and after every `advance` that changed something. The state carries a schema version; an unknown version starts fresh.
- Screens refresh when the engine changes something: the demo root listens to the engine and calls the existing `FinancialScope` refresh methods. Where a screen has no refresh hook (shipment detail funding and progress), add one to `FinancialScope`; real users see no change because nothing else calls it.

## Tasks, in order

Paths are under `production/investor/`.

### 1. Make storage and file access replaceable

- `features/withdrawal/presentation/withdrawal_page.dart` creates `SecureWithdrawalStore` itself. Read `WithdrawalStore` from a provider instead.
- KYC, top-up proof, bank proof and statement export call `file_selector` directly. Put one small file-access interface in front. The demo returns a built-in sample document for picking and keeps the real save dialog for statement export.
- Add `shared_preferences` and `crypto` (the statement hash) to `pubspec.yaml`. Both are official Flutter/Dart packages.

Verify: existing `flutter test` passes, with no behaviour change for real users.

### 2. Port the calculation

- `lib/demo/settlement.dart`: the `calculateV11` port above, plus `allocate`.
- Tests: copy the cases in `calculator.test.mjs` and `calculator-v1.1.test.mjs` and expect the same outputs. Add a property test on random deals: payouts conserve, there is no negative payout, and the demo user's result is greater than zero.

### 3. Record the response shapes

- Run the backend on the disposable local stack (`production/local`, `journey.mjs`) and save one real response per route as `test/demo_contract/`. These are shape references for the tests, not the demo's data.

Verify: every saved response parses with the app's `fromJson` models.

### 4. Build the engine and the mock API

- New `lib/demo/`: `demo_rules.dart`, `demo_state.dart` (JSON-serialisable), `demo_engine.dart` (generator, funding, stages, settlement, wallet, notifications, `advance(now)`), `demo_backend.dart` (the `http.Client`), `demo_session_repository.dart`, `demo_stores.dart`.
- Answer every method in `InvestorApi`, including `register`, `submitKyc` and `registration-eligibility`, which the demo user never reaches. An unknown route returns 404 with the backend's error shape.
- Dates in the start state are relative to the first entry, so history never looks stale.

Verify:
- one test per route, compared with the shape in `test/demo_contract/`;
- an injected clock: a deal appears at 2:00; stages advance only 5–10 s apart; a funded deal is completed within about a minute;
- a journey: invest, then wallet, transactions, portfolio and deal funding agree; after "Profit paid out" the wallet equals 50,000 − invested + payout, to the cent;
- repeating an idempotency key does not charge twice;
- save and reload mid-journey gives the same state; catch-up after 1 hour creates 10 deals, not 30.

### 5. Entry, exit and reset

- Require an authenticated Investor session before exposing Demo Mode; no welcome/sign-in entry or anonymous restore.
- Offer a first-use Home invitation with a compact emerald card, centred transparent cargo-ship illustration overflowing its upper edge, no coins or chart, and the single "Try Demo" action. Show opportunities in a single column with local vector commodity art on pastel backgrounds.
- Expose a Demo Mode switch on Profile, off in the real context and on in the mock context. Switching off returns to real Home without logout; actual logout ends demo access. Demo KYC remains synthetic and approved.
- Scope locally saved practice data to the authenticated account. Restore the saved mode only after real authentication. Keep financial API scopes isolated on transitions.
- "Reset demo" (Profile) asks for confirmation and resets only the practice state.
- Retain a permanent "Demo — pretend money" banner on every demo screen.
- New copy belongs in `l10n/investor_strings.dart`.

Verify: no anonymous entry, first authenticated Home invitation, Profile switch both directions, persistence, reset, logout, real/demo separation and candidate screenshots at mobile and desktop sizes. Acceptance is pending actual CI and device evidence.

### 6. Make sure every feature works

Walk every route in `router/app_router.dart` in the demo: home, shipments and filters, shipment detail, invest, portfolio and groups, investment detail and posted statement, wallet, add funds, withdraw, profile and display name change, bank accounts, documents, notifications, equity, capital, treasury. `/register` and the KYC form are not reachable; KYC status shows approved.

Verify: one widget test per route with the demo backend, with no error or empty-state screens where data is expected.

### 7. Isolation

- A full demo journey makes no real network call and writes nothing to the real secure-storage keys.
- `lib/demo/` must not import Firebase or create a default `http.Client`.
- The demo account ID starts with `demo-`, so the web contribution lock (`shehnat:participation:<account>:...`) cannot collide with a real one.

### 8. Drift guards

- Make `investorEndpoints` in `api/endpoints.dart` complete. Today it misses bank account history, set default and withdrawal outcome.
- A test calls every `InvestorApi` method against a recording client and checks the request matches an entry in `investorEndpoints`, and that the demo backend answers it. A new method without both fails.
- A backend CI check compares `test/demo_contract/` with fresh responses, so a changed shape fails a build instead of relying on someone remembering.

Verify: these tests run in the existing Investor CI workflow.

### 9. Remove the old demo and update records

- Delete `production/investor_demo/` and `.github/workflows/investor-demo.yml`. Remove `investor_demo` from the path list in `.github/scripts/native-acceptance.mjs`.
- Amend #26 and the POL-16 row in `docs/production/OWNER_DECISIONS_20261216.md`: reset by button only, no daily reset.
- Update `GAP-082` and `GAP-084` in `docs/FINDINGS_REGISTER.md`, batch 11 and the POL-16 checkbox in `COMPLETION_PLAN.md`, and the README's demo link, and add `lib/demo/` notes to the README.

Verify: `rg investor_demo` finds only history and backend evidence files.

### 10. Acceptance

- Web: browser run of the journey (enter, invest, watch the stages to profit paid out, add funds, withdraw, refresh mid-way). The network log after entering the demo shows only static files.
- Android and iOS: the same journey on a device or simulator, including in airplane mode, then close and reopen the app and confirm the data is still there.
