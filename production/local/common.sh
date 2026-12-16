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

# A fixed Compose name is not sufficient proof of exclusive ownership.
# Refuse existing volumes or containers owned by a different checkout/project.
assert_disposable_project(){
 local volume=shehnat-adm006_adm006-data existing attached project_ids id labels
 existing="$(docker volume ls --format '{{.Name}}' --filter "name=^$volume$")"
 if [[ -n "$existing" ]]; then
   [[ "$existing" == "$volume" ]] || { echo 'Unexpected volume match' >&2; return 2; }
   labels="$(docker volume inspect --format '{{index .Labels "com.docker.compose.project"}}|{{index .Labels "com.docker.compose.volume"}}' "$volume")"
   [[ "$labels" == 'shehnat-adm006|adm006-data' ]] || { echo 'Refusing non-ADM006 volume' >&2; return 2; }
 fi
 attached="$(docker ps -aq --filter "volume=$volume")"
 project_ids="$(docker ps -aq --filter 'label=com.docker.compose.project=shehnat-adm006')"
 for id in $attached $project_ids; do
   labels="$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project"}}|{{index .Config.Labels "com.docker.compose.service"}}|{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$id")"
   [[ "$labels" == "shehnat-adm006|db|$LOCAL_DIR" ]] || { echo 'Refusing shared volume or unrelated Compose container' >&2; return 2; }
 done
}
