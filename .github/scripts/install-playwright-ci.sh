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
  local source
  for source in "${saved[@]}"; do
    sudo mv "$backup/$(basename "$source")" "$source" || return 1
  done
  rmdir "$backup"
}
cleanup() {
  local status=$?
  trap - EXIT
  if ! restore_sources; then
    echo 'Failed to restore apt source' >&2
    exit 1
  fi
  exit "$status"
}
trap cleanup EXIT
for source in /etc/apt/sources.list.d/microsoft-prod.list /etc/apt/sources.list.d/microsoft-prod.sources; do
  [[ -f "$source" && ! -L "$source" ]] || continue
  # Match the existing local-postgres workaround: never move a mixed feed.
  if grep -Fq 'https://packages.microsoft.com/ubuntu/24.04/prod' "$source" &&
     ! grep -E '^[^#]*https?://' "$source" | grep -Fv 'https://packages.microsoft.com/ubuntu/24.04/prod'; then
    sudo mv "$source" "$backup/$(basename "$source")"
    saved+=("$source")
    echo "Temporarily isolated $(basename "$source")"
  fi
done
# Use the installed project-local binary; never download an implicit version.
./node_modules/.bin/playwright install --with-deps chromium
