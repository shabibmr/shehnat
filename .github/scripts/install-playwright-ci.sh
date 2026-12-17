#!/usr/bin/env bash
# Use only on disposable GitHub-hosted Linux runners. Restore the unrelated
# Microsoft feed after installation; never relax apt signature verification.
set -euo pipefail
if [[ "${GITHUB_ACTIONS:-}" != true || "${RUNNER_ENVIRONMENT:-}" != github-hosted || "${RUNNER_OS:-}" != Linux ]]; then
  echo 'This installer requires a disposable GitHub-hosted Linux runner' >&2
  exit 1
fi
backup="$(mktemp -d "${RUNNER_TEMP:?}/playwright-apt.XXXXXX")"
saved=()
restore_sources() {
  local source failed=0
  for source in "${saved[@]}"; do
    sudo mv -- "$backup/$(basename "$source")" "$source" || failed=1
  done
  rmdir -- "$backup" || failed=1
  return "$failed"
}
cleanup() {
  local status=$?
  trap - EXIT
  if ! restore_sources; then
    echo 'Failed to restore one or more apt sources' >&2
    exit 1
  fi
  exit "$status"
}
trap cleanup EXIT
for source in /etc/apt/sources.list.d/microsoft-prod.list /etc/apt/sources.list.d/microsoft-prod.sources; do
  [[ -f "$source" && ! -L "$source" ]] || continue
  # Exact URI inventory, including non-HTTP schemes: never move mixed feeds
  # or a URL that merely starts with the intended Microsoft feed address.
  urls="$(grep -Eo '[[:alpha:]][[:alnum:]+.-]*:[^[:space:]]+' "$source" | sed 's:/$::' | sort -u)" || continue
  [[ "$urls" == 'https://packages.microsoft.com/ubuntu/24.04/prod' ]] || continue
  sudo mv -- "$source" "$backup/$(basename "$source")"
  saved+=("$source")
  echo "Temporarily isolated $(basename "$source")"
done
# Use the installed project-local binary; never download an implicit version.
./node_modules/.bin/playwright install --with-deps chromium
