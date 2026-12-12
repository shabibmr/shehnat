# Shehnat local verification (macOS)

This is the local test entry point for the Shehnat monorepo. It avoids GitHub Actions usage and never deploys, applies remote migrations, publishes apps, or changes financial release gates.

## Requirements

- macOS (Apple Silicon or Intel)
- Git
- Flutter SDK (includes Dart)
- Node.js and npm for production Node packages
- Xcode command-line tools for iOS-specific builds/tests
- Docker Desktop and Supabase CLI only when running local database tests

Install/verify the core toolchain:

```bash
xcode-select --install
brew install --cask flutter
brew install node
brew install supabase/tap/supabase
flutter doctor -v
node --version
npm --version
supabase --version
```

If Flutter is already installed through FVM or another version manager, keep using the repository's pinned version rather than installing a second SDK. Check the repository for `.fvmrc`/FVM configuration before running.

## Run the production package checks

From the repository root:

```bash
chmod +x scripts/verify_all.sh
./scripts/verify_all.sh
```

The script discovers Flutter manifests under `production/` (not prototype/MockUI trees) and runs, per package:

1. `flutter pub get`
2. Dart formatting check (does not rewrite files)
3. `flutter analyze`
4. All unit and widget tests with expanded output and coverage

It also discovers production Node packages that define an npm `test` script. It uses `npm ci` only when a lockfile exists. Review any skipped Node package and run its documented command if it uses another package manager or test runner.

## Reports and generated files

- Consolidated result: `.local-verification/summary.txt`
- Flutter coverage: each package's `coverage/lcov.info`

Coverage and local verification output are generated artifacts; do not commit them unless the project explicitly requires them. Add these paths to `.gitignore` if not already ignored:

```gitignore
.local-verification/
**/coverage/
```

## Separate verification that needs services/devices

The script intentionally does not start containers, reset databases, or target remote environments.

- **Supabase/PostgreSQL:** start a disposable local Supabase stack using the repository's documented local runbook, then run `supabase test db` from the directory containing `supabase/config.toml`. Never point local test commands at production or shared staging.
- **Backend/API:** run the package's documented test command and required local PostgreSQL/Redis services; Node `npm test` packages are included when a lockfile and test script are present.
- **Flutter integration tests:** use a booted simulator/device and run the app's documented `flutter test integration_test` command separately.
- **Native release builds:** use approved local signing configuration. The script does not sign or publish artifacts.
- **Staging/UAT:** manual, authorized acceptance remains separate from automated local tests.

## Failure handling

The script continues after package-level failures and exits non-zero if any executed check fails. Fix the first failing package, rerun the full script, and retain the summary for review. It does not mark tasks complete automatically: update the relevant task tracker only after reviewing the output and confirming the intended test scope actually ran.
