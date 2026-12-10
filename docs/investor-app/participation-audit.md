# Shehnat Investor App audit and participation implementation

Date: 10 December 2026. Baseline: `63bc887` (`feat/investor-models-widgets`). Work is isolated on branch `codex/investor-participation` at `C:\Users\91991\.codex\worktrees\investor-participation\shehnat`. Existing modifications in the original checkout were preserved.

## Repository audit

The current production target is `production/investor` (Flutter, Riverpod, GoRouter) with `production/backend` (Fastify, TypeScript, PostgreSQL). `Demo/` is a separate implementation. The root agent guide and several READMEs predate the production adapters; actual code and relevant accepted ADRs were checked before implementation.

| Finding | Evidence and consequence | Action |
|---|---|---|
| Investor journey was largely placeholder UI | API models and methods existed, but discovery, detail, contribution, wallet and portfolio pages displayed scaffold text/sample links. | Replaced seven screens with data-driven views using the new Shehnat package. |
| Investor detail and own holdings APIs were missing | Only the summary listing feed and funding view were available. | Added approved listing detail plus own portfolio/listing-holding reads. |
| Execution intentionally gated | `fund_listing` checks `internal_funding_enabled()`, approved rules, eligibility and exact ledger entries. | Preserved every write gate. No setting or real balance was changed. |
| Wallet reported a hardcoded capability | `financialExecutionEnabled:false` could not reflect a reviewed future release of the existing gate. | Wallet now reads the existing gate; false remains its default. |
| Android release manifest lacked network permission | Only the debug/profile scaffolding supplied network access. | Added `android.permission.INTERNET` to the main manifest. No cleartext-security exception was added. |
| Authentication integration remains incomplete | API expects OIDC; the provider has not been chosen. Debug token entry is already present. | Retained the existing auth contract and route guards; no fake password/OTP provider added. |
| Production financial disclosures/consent need completion | Current command accepts an amount and idempotency key. The UI can reference pinned rules but there is no completed legal-consent endpoint. | Added risk acknowledgement and approved-version/rule references. Persisted consent and complete fee disclosures remain release work. |
| Browser deployment needs origin configuration | Backend has no CORS registration and the Flutter development server is a separate origin. | Documented same-origin proxy or explicit approved origin allowlist as a deployment requirement. |
| Dependency audit reports existing issues | Installed backend graph reports 1 high and 3 moderate findings in Swagger UI/static and glob/minimatch. Swagger is optional and disabled unless configured. | Recorded for a reviewed upgrade. No unrelated major-version dependency migration was bundled into this slice. |
| Reproducible backend lockfile is not tracked | Root `.gitignore` excludes `package-lock.json`. | Preserved the convention; documented this audit finding. |
| Runtime mismatch on host | System Node was 22; backend requires >=24. | Verified tests with a checksum-verified portable official Node 24.24.0 runtime, without changing the global installation. |
| PostgreSQL runtime validation needs a disposable database | No `DATABASE_URL` was supplied to this run. Existing database tests skip under that condition. | Added a real-PostgreSQL read smoke test for the configured integration suite; all database skips are reported separately. |

The audit covered app routes, authentication/session interfaces, money models, participation/funding, wallet, investor reads, selected financial migrations and ADRs, test setup and dependency metadata. It did not exercise external services or establish production readiness.

## Implemented participation slice

1. Overview and Opportunities load the actual listing feed. Loading, empty, unavailable and verification-required states are explicit; there is no fabricated runtime listing fallback.
2. Opportunity detail loads the approved version, origin/destination names, target/raised/remaining funding, minimum participation, Investor share, planned cycle and rule references.
3. Participation converts USD input directly to integer cents using `BigInt`. It rejects signs, scientific notation, grouping commas, excessive precision and zero. Client validation respects wallet balance, remaining capacity and the exact-final-remainder exception to the minimum.
4. Review displays the contribution and wallet debit, risk acknowledgement and pinned rule reference. Reviewing alone never sends a money command.
5. Confirmation is disabled unless the current server capability and account checks permit it. The existing server command remains authoritative and atomic.
6. The intent's amount/key is saved in secure storage before the request. An unknown outcome survives navigation/restart and retries the exact same key and amount. A successful replay shows the original receipt. A definitive first-request rejection permits editing; a rejected retry after an uncertain earlier outcome keeps replay protection.
7. Only a valid server contribution/journal receipt produces confirmation. Wallet and holdings providers are invalidated after success. A secure-storage cleanup failure cannot turn an acknowledged contribution into a failure.
8. Portfolio and holding detail read only the signed-in investor's records. Wallet displays available balance, separate holds and recent ledger activity. Capital, refunds and realised returns are not conflated.

## Design integration and domain decisions

The supplied `shehnat_ui` package is vendored under `production/packages/shehnat_ui`, including its semantic token extension, components, original logo and OFL fonts. The app uses its Light theme. The newer user-approved mobile kit supersedes the older draft web typography/colors while retaining ADR 0005's single-theme launch.

Repository money contracts take precedence over the design gallery's sample currency: production amounts remain **USD integer-cent strings**, never floats. Existing server investor permissions/KYC checks remain authoritative. Investor read views do not disclose uploaded documents, counterpart identity or other investors' journal references.

The existing 15 investor + 2 equity routes remain. Authentication/KYC form completion, payment top-up/withdrawal execution, detailed operational timelines, settlement figures, notification inbox and equity functionality were not expanded into this slice.

## Validation

- Flutter regression suite and opt-in capture run: **24 tests passed**. Includes the original 17-screen walk and new success/gated/rejected/recovery/empty/unapproved cases.
- Backend: TypeScript build passed. Node 24 suite: **16 passed, 7 skipped, 0 failed**. Skips require a configured disposable PostgreSQL database.
- Added PostgreSQL integration smoke coverage for the new read SQL, but it was skipped locally; injected route tests are not represented as database execution.
- Final analyzer: **clean**. Release web build: **passed**. Previews were captured from the implemented Flutter app. See `VALIDATION.md` for exact checks and limits.

## Before any real-funds release

Complete OIDC, run the migrated PostgreSQL integration suite under reviewed runtime grants, resolve dependency advisories, supply complete approved financial disclosures and persist consent evidence, and configure HTTPS/origin handling. Release of the existing financial gate remains a separate deployment decision. No gate, external payment or production deployment was enabled during this work.

## Review and apply

The implementation was developed in the isolated worktree. The user subsequently authorised committing and pushing this branch; Git history records the delivery commit. The delivery includes a binary-safe Git patch against baseline `63bc887`, a source overlay of changed files, and previews rendered with synthetic test data. Review/apply the patch with Git's normal conflict checks; it does not merge or overwrite the original working tree automatically.
