#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
app="$PWD"
root="$(git rev-parse --show-toplevel)"
target=web
backend=none
while [[ $# -gt 0 ]]; do
 case "$1" in
 web|android|ios|all) target="$1";;
 --backend) backend=unit;;
 --disposable-db) backend=database;;
 *) echo 'Usage: bash scripts/verify-release.sh [web|android|ios|all] [--backend|--disposable-db]' >&2; exit 2;;
 esac
 shift
done
command -v flutter >/dev/null || { echo 'Flutter SDK required' >&2; exit 1; }
command -v python3 >/dev/null || { echo 'Python 3 required' >&2; exit 1; }
if [[ "$target" == ios || "$target" == all ]]; then
 [[ "$(uname)" == Darwin ]] || { echo 'macOS required for iOS' >&2; exit 1; }
 command -v xcodebuild >/dev/null
fi
if [[ "$backend" != none ]]; then
 command -v node >/dev/null; command -v npm >/dev/null
 node -e 'if(Number(process.versions.node.split(".")[0])<24)process.exit(1)' || { echo 'Node 24+ required' >&2; exit 1; }
fi
# Never inherit an external database connection or provider configuration.
unset DATABASE_URL RESTRICTED_ONBOARDING_DATABASE_URL PGHOST PGPORT PGUSER PGPASSWORD PGDATABASE PGOPTIONS PGSERVICE PGSERVICEFILE PGSSLMODE
out="$(mktemp -d "$app/.dart_tool-verify.XXXXXXXX")"
echo "Private local evidence: $out"
printf 'step\tresult\tseconds\n' > "$out/results.tsv"
git rev-parse HEAD > "$out/commit.txt"
git status --porcelain > "$out/worktree.txt"
failed=0
run(){
 local name="$1" start rc
 shift
 start="$(date +%s)"
 echo "Running $name"
 if "$@" > "$out/$name.log" 2>&1; then rc=0; else rc=$?; failed=1; fi
 printf '%s\t%s\t%s\n' "$name" "$rc" "$(( $(date +%s)-start ))" >> "$out/results.tsv"
 echo "$name: exit $rc (private log: $out/$name.log)"
 return "$rc"
}
run toolchain flutter --version --machine || exit 1
python3 - "$out/toolchain.log" <<'PY'
import json,sys
v=json.load(open(sys.argv[1]))
if v.get("frameworkVersion")!="3.50.2" or v.get("channel")!="stable":
    raise SystemExit("Expected CI-pinned Flutter 3.50.2 stable")
if not v.get("dartSdkVersion","").startswith("3."):
    raise SystemExit("Unexpected Dart version")
PY
run dependencies flutter pub get --enforce-lockfile || exit 1
run lockfile git diff --exit-code HEAD -- pubspec.lock pubspec.yaml || exit 1
run analysis flutter analyze --no-pub || true
run tests flutter test --no-pub --coverage --machine || true
run test_report python3 scripts/summarize-tests.py "$out/tests.log" "$out/test-summary.json" || true
if [[ -f coverage/lcov.info ]]; then
 cp coverage/lcov.info "$out/lcov.info"
else
 echo 'Coverage output absent' >&2; failed=1
fi
run web flutter build web --release --no-pub --base-href /deal-broker/ || true
if [[ "$target" == android || "$target" == all ]]; then
 run android flutter build apk --debug --no-pub || true
fi
if [[ "$target" == ios || "$target" == all ]]; then
 run ios flutter build ios --simulator --debug --no-codesign --no-pub || true
fi
if [[ "$backend" != none ]]; then
 cd "$root/production/backend"
 if run npm_ci npm ci --no-audit --no-fund && run npm_lockfile git diff --exit-code HEAD -- package.json package-lock.json; then
  if [[ "$backend" == database ]]; then
   run backend_database bash "$app/scripts/verify-disposable-db.sh" "$root" || true
  else
   run backend_no_db npm test || true
   echo 'Database-dependent tests may be skipped; not integration acceptance.'
  fi
 else
  failed=1
 fi
fi
echo 'No signing, deployment, financial activation or UAT performed.'
echo "Review $out/results.tsv and test-summary.json. Logs may contain synthetic sensitive data; do not commit or share raw logs."
exit "$failed"
