#!/usr/bin/env bash
set -euo pipefail
investor_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../investor" && pwd)"
exec python3 "$investor_dir/scripts/build_investor.py" staging web --staging-workflow "$@"
