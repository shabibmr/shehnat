# Shehnat Investor

Flutter app for individual investors, including the two equity-investor screens. Targets iOS, Android and web. It talks to `production/backend` at `/api/v1`. The Demo app is a separate product and is not this client.

## Run it

```sh
cd production/investor
flutter pub get
flutter run -d chrome
```

The API defaults to `http://localhost:8080`. Override it with `--dart-define=API_BASE_URL=http://10.0.2.2:8080` for an Android emulator.

| Command | What it does |
|---|---|
| `flutter test` | Route guards, money formatting, API client and a walk of all 17 screens |
| `flutter analyze` | Static analysis |

## Sign-in

The server expects an OIDC access token. The provider is not selected yet (`TASKS.md` section 3), so there is no password login.

Debug builds, and release builds started with `--dart-define=ALLOW_DEV_TOKEN=true`, show a field on Login where you can paste a bearer token. The token is stored with `flutter_secure_storage`. Release builds hide that field.

`POST /api/v1/auth/register` still needs a verified OIDC email. The register screen does not pretend otherwise.

## Screens

The long inventory is 71 logical screens in `docs/investor-app/navigation-and-screen-specification.md`. This scaffold is the 15 + 2 route set: fifteen investor screens, plus equity and treasury profit. Splash is the restore state on Welcome, not its own route. Shipment progress and the settlement statement share Investment detail. Notifications sit on Profile until an inbox API exists.

| ID | Route | Screen |
|---|---|---|
| AUTH-02 | `/welcome` | Welcome |
| AUTH-03 | `/login` | Login |
| REG-01 | `/register` | Register |
| REG-04 | `/kyc` | KYC documents |
| REG-12 | `/kyc/status` | KYC status |
| DASH-01 | `/home` | Home |
| SHP-01 | `/shipments` | Shipments |
| SHP-03 | `/shipments/:id` | Shipment detail |
| SHP-11 | `/shipments/:id/invest` | Invest |
| INV-01 | `/portfolio` | Portfolio |
| INV-03 | `/portfolio/:id` | Investment detail |
| WAL-01 | `/wallet` | Wallet |
| WAL-02 | `/wallet/add` | Add funds |
| WAL-05 | `/wallet/withdraw` | Withdraw |
| PROF-01 | `/profile` | Profile |
| EQ-01 | `/profile/equity` | Equity |
| EQ-07 | `/profile/equity/treasury` | Treasury profit |

Equity routes redirect to Profile until the equity preview is on. That switch is local and only in debug builds. The server has no equity flag yet, and the app must not grant equity by itself.

The screen list in code is `lib/router/screens.dart`.

## API

`docs/api.md` lists every endpoint this app uses. Live routes have methods on `InvestorApi`. Proposed routes are named there and are not called.

## Conventions

- **Money.** The API sends integer cents as strings. Format with `usdFromCents` or `MoneyText`. A JSON number is rejected. Do not parse money as a float.
- **Models.** `lib/models/records.dart` parses the live account, party, KYC, listing, funding and wallet payloads. Account status and KYC status stay separate fields.
- **Shared widgets.** `lib/widgets/shared.dart` holds the status line, money text, figure row, listing row, transaction row, and the loading, empty and error body.
- **State.** Riverpod. `sessionProvider` holds the token and the local equity preview. Read it with `ref.watch` in `build`.
- **Navigation.** GoRouter. `context.go` switches tabs. `context.push` opens a detail. Auth redirects live in `redirectFor`.
- **Theme.** `lib/theme/shehnat_theme.dart`, copied from `docs/design-system/assets/Flutter/shehnat_theme.dart`. Widgets take colours from the theme.
- **Access.** Hiding a route is not authorization. The server checks the investor role, KYC and restrictions.

## Not in this scaffold

Real OIDC, the KYC form, live listing data, the contribution form, top-up, withdrawal, portfolio, settlement figures, notifications, localization beyond these English strings, and the other 54 logical screens from the navigation spec.
