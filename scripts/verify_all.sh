#!/usr/bin/env bash
# Run repository-local checks without GitHub Actions.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPORT_DIR="${ROOT}/.local-verification"
mkdir -p "$REPORT_DIR"
SUMMARY="${REPORT_DIR}/summary.txt"
: > "$SUMMARY"

PASS=0
FAIL=0
SKIP=0
TOTAL=0

log() { printf '%s\n' "$*" | tee -a "$SUMMARY"; }

run_check() {
  local label="$1"; shift
  TOTAL=$((TOTAL + 1))
  printf '\n==> %s\n' "$label"
  if "$@"; then
    PASS=$((PASS + 1))
    log "PASS  $label"
  else
    FAIL=$((FAIL + 1))
    log "FAIL  $label"
  fi
}

skip_check() {
  SKIP=$((SKIP + 1))
  log "SKIP  $1"
}

command -v flutter >/dev/null 2>&1 || {
  echo "Flutter is required. Install Flutter and rerun." >&2
  exit 2
}
command -v dart >/dev/null 2>&1 || {
  echo "Dart is required (normally included with Flutter)." >&2
  exit 2
}

log "Shehnat local verification"
log "Started: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
log "Host: $(uname -srm)"
log "Root: $ROOT"

# Production Flutter packages only. Prototype and generated trees are excluded.
while IFS= read -r -d '' manifest; do
  package_dir="$(dirname "$manifest")"
  package_name="${package_dir#"$ROOT"/}"
  [ "$package_dir" = "$ROOT" ] && package_name="root"

  printf '\n----------------------------------------\n'
  printf 'Flutter package: %s\n' "$package_name"
  printf '%s\n' '----------------------------------------'

  (
    cd "$package_dir" || exit 1
    flutter pub get
  ) || { FAIL=$((FAIL + 1)); TOTAL=$((TOTAL + 1)); log "FAIL  $package_name / flutter pub get"; continue; }
  PASS=$((PASS + 1)); TOTAL=$((TOTAL + 1)); log "PASS  $package_name / flutter pub get"

  # Format authored Dart sources, not generated platform/build output.
  run_check "$package_name / Dart format" bash -c '
    cd "$1" || exit 1
    paths=(lib)
    [[ -d test ]] && paths+=(test)
    dart format --output=none --set-exit-if-changed "${paths[@]}"
  ' _ "$package_dir"
  run_check "$package_name / Flutter analyze" bash -c \
    'cd "$1" && flutter analyze' _ "$package_dir"

  if [ -d "$package_dir/test" ]; then
    run_check "$package_name / Unit and widget tests" bash -c \
      'cd "$1" && flutter test --reporter expanded --coverage' _ "$package_dir"
  else
    skip_check "$package_name / Unit and widget tests (no test/ directory; add tests when the package has testable behavior)"
  fi
done < <(
  find "$ROOT/production" \
    \( -name .git -o -name build -o -name .dart_tool -o -name node_modules \
       -o -name .symlinks -o -name Pods \) -prune -o \
    -name pubspec.yaml -print0 2>/dev/null
)

# Run Node test suites only where package.json explicitly defines a test script.
if command -v node >/dev/null 2>&1 && command -v npm >/dev/null 2>&1; then
  while IFS= read -r -d '' manifest; do
    package_dir="$(dirname "$manifest")"
    package_name="${package_dir#"$ROOT"/}"
    has_test="$(node -e 'const p=require(process.argv[1]); process.stdout.write(p.scripts?.test ? "yes" : "no")' "$manifest")"
    [ "$has_test" = "yes" ] || continue

    if [ -f "$package_dir/package-lock.json" ]; then
      run_check "$package_name / npm ci" bash -c 'cd "$1" && npm ci' _ "$package_dir"
    else
      skip_check "$package_name / npm ci (no package-lock.json; dependencies not installed by this script)"
    fi

    # ADM-006 browser tests require the isolated stack and generated synthetic
    # fixtures from production/local/start.sh; never start/reset that stack here.
    if [ "$package_name" = "production/local" ] && [ ! -f "$package_dir/.state/ready" ]; then
      skip_check "$package_name / npm test (local ADM-006 stack not ready; follow production/local/README.md, start.sh, then run npm test separately)"
    else
      run_check "$package_name / npm test" bash -c 'cd "$1" && npm test' _ "$package_dir"
    fi
  done < <(
    find "$ROOT/production" \
      \( -name .git -o -name node_modules -o -name build -o -name .dart_tool \) -prune -o \
      -name package.json -print0 2>/dev/null
  )
else
  skip_check "Node suites (Node.js/npm not installed)"
fi

log ""
log "========== SUMMARY =========="
log "Checks: $TOTAL | Passed: $PASS | Failed: $FAIL | Skipped: $SKIP"
log "Finished: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
log "Detailed Flutter coverage files are generated inside each package's coverage/ directory."
log "This script does not run device integration tests, live staging UAT, or destructive database resets."
log "Supabase pgTAP tests must be run separately with a locally started, disposable Supabase stack."

if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
if [ "$TOTAL" -eq 0 ]; then
  echo "No production Flutter checks were discovered; verify repository layout." >&2
  exit 2
fi
exit 0
