#!/usr/bin/env bash
set -euo pipefail
[[ "${1:-}" == '--confirm-disposable-adm006' && $# == 1 ]] || { echo 'Usage: reset.sh --confirm-disposable-adm006' >&2; exit 2; }
source "$(dirname "$0")/common.sh"
[[ ! -L "$STATE" ]] || { echo 'Refusing state symlink' >&2; exit 2; }
assert_disposable_project
dc down --volumes
rm -rf -- "$STATE"
