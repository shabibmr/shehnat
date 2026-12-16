# ADM-006 disposable local integration
Linux/WSL or Bash with local Docker Compose v2, Node 24, OpenSSL, curl and PostgreSQL client. Never use a remote Docker context, external DB or live credentials. The fixed Compose project shehnat-adm006 binds PG18 to 127.0.0.1:55418. Backend is loopback :58080, Vite :55173, ephemeral HTTPS JWKS :54443. The backend trusts only the extra ephemeral test certificate, with normal TLS verification; no production JWT bypass. Test tokens include synthetic TOTP claim, not real Firebase MFA evidence. The scanner is a fixture-only stub, not ClamAV validation.
 
1. `bash production/local/start.sh` (foreground; clean database required). npm ci and the actual backend server entrypoint; deterministic staff subjects, encrypted synthetic KYC and Broker evidence, listing fixtures. Do not open to untrusted users.
2. In another shell: `cd production/local && npm ci && npx playwright install chromium && npm test`. Browser tests mutate synthetic requests; run once per fresh stack. `bash production/local/verify-runtime.sh` from repository root checks restricted direct login and gates.
3. Ctrl-C start supervisor, then `bash production/local/stop.sh`. To remove **only** the fixed disposable project volume and local state: `bash production/local/reset.sh --confirm-disposable-adm006`. No automatic destructive reset.
4. To reproduce full PG18 SQL/backend validation, use the separate PG18 CI job; it uses a different disposable database. Existing PG17 CI is unchanged.

## Investor journey (web app)
With the stack ready (step 1), from the repository root:

1. `node production/local/journey.mjs` once per fresh stack. It adds a live Listing, approves a synthetic investor, turns on internal funding, manual bank and withdrawals in this disposable database, and funds the Wallet with USD 25,000 through the two-person Top-up.
2. In another shell: `node production/local/investor-proxy.mjs`.
3. In another shell: `cd production/investor && flutter pub get && flutter run -d web-server --web-port 55175 --dart-define=INVESTOR_ENVIRONMENT=development --dart-define=API_BASE_URL=http://127.0.0.1:55174`.
4. Open http://127.0.0.1:55174 and paste the output of `node production/local/identity.mjs token funded-investor`. A token lasts 15 minutes. The other synthetic subjects (`investor`, `owner`) work the same way.

Known acceptance gap: initial browser coverage is not yet complete for all ADM-006 scenarios (decisions, full evidence/recovery, multi-shipment, master edits, concurrency and persisted-state assertions need extension). See task register. Never treat this as live Firebase, staging or financial approval.
