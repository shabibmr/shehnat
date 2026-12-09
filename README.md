# Shehnat

A global profit-sharing container-export investment platform, operated from the UAE, with every amount in US dollars. See `PROJECT_CONTEXT.md` for the short brief and `PROJECT_OVERVIEW.md` for the full explanation.

## Layout

```
backend/                Node 22 API, no third-party packages (npm test, npm start)
apps/
  investor/             Flutter: iOS + Android
  manager/              Flutter: iOS + Android + web
  admin/                Flutter: staff console, web + desktop
packages/
  shehnat_core/         pure Dart: money in cents, USD formatting, form checks
  shehnat_api/          API client for backend/
  shehnat_ui/           brand theme and shared widgets
pubspec.yaml            Dart pub workspace tying apps/ and packages/ together
prototypes/
  web-demo/             current web app for all roles, served by backend/
  mockui/               throwaway click-through prototypes (v4 = newer rules)
docs/                   ADRs, design system, business requirements, investor app spec
scripts/deploy.sh       deploys prototypes/mockui/v4
```

## Run

```sh
cd backend && npm test && npm start       # API + web demo on http://localhost:8080
flutter pub get                           # at the repo root, once Flutter is installed
cd apps/investor && flutter run           # after creating platform folders (see app README)
```
