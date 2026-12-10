# Shehnat Investor

Flutter Investor App for iOS, Android and web. Uses `production/backend` under `/api/v1`, Flutter BLoC for authentication, temporary Riverpod feature providers, and GoRouter. The Demo application remains a separate implementation.

## Participation journey

Implemented screens now load actual API data: Overview, Opportunities, Opportunity details, Participate, Portfolio, Your contribution and Wallet. The original 15 investor + 2 equity route inventory is retained. No sample listings or fabricated balances are used as runtime fallback.

The flow is discovery → approved terms → exact USD amount → review and risk acknowledgement → confirmation → contribution/journal references → refreshed wallet and own portfolio. All money is integer-cent strings. The UI never computes a financial return or uses floating-point amounts.

The contribution amount and idempotency key are saved to secure storage before dispatch, scoped by account and listing. Unknown results keep the same request across navigation/restart. Retrying recovers the existing server result. A definitive first-request rejection permits editing; a rejected retry after an uncertain result retains replay protection. Only a valid server receipt produces a success screen.

The backend controls execution. `financialExecutionEnabled` reads the existing `internal_funding_enabled()` gate, which remains false by default. This work does not enable it. KYC, permissions, balance, minimum/final-remainder and funding capacity are still checked server-side by the atomic funding command.

## Design system

The local package `../packages/shehnat_ui` contains the Shehnat tokens, components, original logo and bundled OFL fonts from the supplied design-system handoff. The app uses its Light theme. This follows the user's newer mobile kit (Manrope/Inter, ivory/emerald/gold), superseding the historical draft web styling while retaining ADR 0005's one-theme launch. Mint is not exposed as an app preference.

## Run and test

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080
```

Use `http://10.0.2.2:8080` for an Android emulator when running a compatible local development API. Release deployments need a configured HTTPS API origin. The main Android manifest includes Internet permission. iOS/Android release builds were not validated on this Windows host.

Browser clients need an approved same-origin reverse proxy or an explicit backend CORS deployment configuration; the current backend does not configure cross-origin access. Do not disable browser security to work around this.

## Authentication and remaining scope

The server expects a verified OIDC access token; the provider is not yet selected. The pasted-token entry is strictly debug-only. AuthBloc validates registered customer sessions through GET /api/v1/me before persistence. Welcome and login render BLoC loading, failure and retry states. The temporary Riverpod session projection keeps existing feature providers compatible until migration completes. Production sign-in and provider token refresh are not implemented. No password/OTP flow was invented.

Remaining release work includes OIDC integration, complete approved financial-term disclosures and version-pinned consent persistence, real PostgreSQL/runtime-grant verification, payment/withdrawal adapters, richer shipment timelines and settlement statements, notifications, localization and deployment. The risk acknowledgement here is a UI condition, not a persisted legal-consent record. Portfolio reads show recorded capital/refunds and never pretend that they are settled profit.

See `docs/api.md` for endpoint contracts and `../../docs/investor-app/participation-audit.md` for the implementation audit.
