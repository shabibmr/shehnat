#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
command -v flutter >/dev/null || { echo 'Flutter SDK is required' >&2; exit 1; }
flutter --version
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --coverage
flutter build web --release --no-pub --base-href /deal-broker/
case "${1:-web}" in
 web) ;;
 android) flutter build apk --debug --no-pub ;;
 ios) [[ "$(uname)" == Darwin ]] || { echo 'macOS required' >&2; exit 1; }
      flutter build ios --simulator --debug --no-codesign --no-pub ;;
 *) echo 'Usage: bash scripts/verify-release.sh [web|android|ios]' >&2; exit 2 ;;
esac
echo 'Local checks passed for selected targets only. No signing, deployment or UAT performed.'
