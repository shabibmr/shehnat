# SHEHNAT Investor

The Flutter Investor app targets web, Android and iOS. It uses BLoC and Cubit for session, access and feature state, GoRouter for navigation, and the shared [Shehnat UI package](../packages/shehnat_ui). Authenticated API requests go to `production/backend` under `/api/v1`. The isolated demo is built from [investor_demo](../investor_demo).

Firebase Google sign-in supplies a verified identity. The backend owns account eligibility, KYC restrictions, route capabilities and financial authorization. Local debug development supports a pasted test token. Signed Android and iOS Google sign-in on a physical device remains outstanding (roadmap 02.17 and 02.18). The app tears down its account-scoped API and financial state when the session changes.

The merged app supports registration and KYC submission, approved shipment discovery, reviewed contributions, versioned portfolio/progress reads, posted returns, wallet and deposit history, reviewed withdrawal requests, an inbox and authorized equity statements. The [roadmap](TASKS.md) records remaining work and acceptance for each of the 18 parent tasks.

## Local development and verification

Run from `production/investor` using Flutter 3.50.2.

```sh
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter run -d chrome --dart-define=INVESTOR_ENVIRONMENT=development
```

Development debug defaults to `http://localhost:8080`. An Android emulator can reach a compatible local backend via `--dart-define=API_BASE_URL=http://10.0.2.2:8080`. Use the staging reverse proxy or an approved local same-origin proxy for browser API traffic.

Use `INVESTOR_ENVIRONMENT=testing` for debug tests with injected fixtures or a disposable API and explicit test Firebase options. CI release smoke artifacts are disconnected synthetic builds. Follow the [build and signing runbook](docs/PRODUCTION_RUNBOOK.md) for staging and production artifacts.

[API contracts](docs/api.md) · [Current navigation](docs/NAVIGATION.md) · [Completion plan](COMPLETION_PLAN.md) · [Release acceptance](docs/RELEASE_ACCEPTANCE.md)
