#!/usr/bin/env bash
set -euo pipefail

# The hosted Ubuntu image includes an unrelated Microsoft package feed. Its
# HTTP 403 can abort Playwright's apt dependency installation before tests run.
# Leave all other repositories and signature verification intact.
saved_sources=()
source_backup=''
restore_sources() {
  local status=$?
  local source
  trap - EXIT
  for source in "${saved_sources[@]}"; do
    if ! sudo mv -- "$source_backup/$(basename "$source")" "$source"; then
      status=1
    fi
  done
  if [[ -n "$source_backup" ]]; then
    rmdir -- "$source_backup" || status=1
  fi
  exit "$status"
}

if [[ "${RUNNER_OS:-}" == Linux && "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ENVIRONMENT:-}" == github-hosted ]]; then
  source_backup="$(mktemp -d "${RUNNER_TEMP:?}/playwright-apt.XXXXXX")"
  trap restore_sources EXIT
  for source in /etc/apt/sources.list.d/microsoft-prod.list /etc/apt/sources.list.d/microsoft-prod.sources; do
    [[ -f "$source" && ! -L "$source" ]] || continue
    # Never move a mixed-source file, even if its filename is microsoft-prod.
    urls="$(grep -Eo 'https?://[^[:space:]]+' "$source" | sed 's:/$::' | sort -u)" || continue
    [[ "$urls" == 'https://packages.microsoft.com/ubuntu/24.04/prod' ]] || continue
    sudo mv -- "$source" "$source_backup/$(basename "$source")"
    saved_sources+=("$source")
  done
fi

# Keep the real browser and dependency installation mandatory and fail closed.
npx playwright install --with-deps chromium
