#!/usr/bin/env bash
set -euo pipefail
LOCAL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "$LOCAL_DIR/../.." && pwd -P)"
STATE="$LOCAL_DIR/.state"
# Never inherit remote Docker endpoint or use a caller-provided Compose file.
[[ -z "${DOCKER_HOST:-}" && -z "${DOCKER_CONTEXT:-}" ]] || { echo 'Refusing Docker endpoint override' >&2; exit 2; }
endpoint="$(docker context inspect --format '{{.Endpoints.docker.Host}}' "$(docker context show)")"
case "$endpoint" in unix://*|npipe://*) ;; *) echo 'Local Docker context required' >&2; exit 2;; esac
dc(){ docker compose --project-name shehnat-adm006 --project-directory "$LOCAL_DIR" --env-file /dev/null -f "$LOCAL_DIR/compose.yml" "$@"; }
owner_url='postgresql://adm006_owner:adm006-disposable-owner@127.0.0.1:55418/adm006_browser'
runtime_url='postgresql://adm006_api:adm006-disposable-api@127.0.0.1:55418/adm006_browser'
validation_url='postgresql://adm006_owner:adm006-disposable-owner@127.0.0.1:55418/adm006_validation'
# Use the selected Compose container, not arbitrary DATABASE_URL.
sql(){ dc exec -T db psql -X -v ON_ERROR_STOP=1 -U adm006_owner -d adm006_browser "$@"; }
