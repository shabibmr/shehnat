#!/usr/bin/env bash
set -euo pipefail
target="${1:?target required}"
base=0b9548c2e0e5b3bd45d590ddbc7980ee036b75c4
# Only an isolated GitLab service database; never consume externally configured URLs.
export DATABASE_URL=postgresql://postgres:ci-disposable-only@postgres:5432/shehnat_ci
export RESTRICTED_ONBOARDING_DATABASE_URL=postgresql://shehnat_ci_onboarding:ci-onboarding-only@postgres:5432/shehnat_ci
unset SUPABASE_DB_URL DIRECT_URL
git config user.name "Disposable CI integration"
git config user.email "ci@example.invalid"
fetch_exact(){
  local branch="$1" sha="$2"
  git fetch --no-tags origin "refs/heads/$branch"
  if [[ "$(git rev-parse FETCH_HEAD)" != "$sha" ]]; then echo "HEAD drift: $branch"; exit 1; fi
}
if [[ "$target" == combined || "$target" == combined-batch1 ]]; then
  fetch_exact main "$base"
  git checkout --detach "$base"
  while IFS=
    if ! git merge --no-edit --no-ff "$sha"; then
      echo "BLOCKED: integration conflict in $name ($sha)"
      git diff --name-only --diff-filter=U
      git merge --abort
      exit 1
    fi
  done </tmp/shehnat-refs.tsv
else
  row=$(awk -F '\t' -v target="$target" '$1==target{print}' /tmp/shehnat-refs.tsv)
  IFS=$'\t' read -r name branch sha <<< "$row"
  [[ "$name" == "$target" && -n "$sha" ]]
  fetch_exact "$branch" "$sha"
  git checkout --detach "$sha"
fi
echo "SOURCE: $(git rev-parse HEAD)"
node --version
python3 --version
psql --version
ready=0
for i in $(seq 1 60); do
 if pg_isready -h postgres -U postgres -d shehnat_ci; then ready=1; break; fi
 sleep 1
done
[[ "$ready" == 1 ]]
psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -c 'select version(), current_database(), current_user'
status=0
run(){ local label="$1"; shift; echo "=== $label ==="; if "$@"; then echo "PASS $label"; else echo "FAIL $label"; status=1; fi; }
db_ok=0
if bash database/validate.sh; then
  if psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE shehnat_ci_onboarding LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD 'ci-onboarding-only';
GRANT shehnat_api_onboarding,shehnat_api_staff_review,shehnat_api_trade TO shehnat_ci_onboarding;
SQL
  then db_ok=1; echo "PASS fresh migrations, SQL and race checks"; else status=1; fi
else
  echo "FAIL database validation"; status=1
fi
if (cd production/backend && npm ci --no-audit --no-fund); then
  run lockfile git diff --exit-code -- production/backend/package.json production/backend/package-lock.json
  if (cd production/admin && npm ci --no-audit --no-fund); then
    run api_generate npm --prefix production/admin run gen:api
    run api_repeatability npm --prefix production/admin run gen:api:check
    run api_tracked git ls-files --error-unmatch production/admin/src/api/schema.d.ts
    run api_drift git diff --exit-code -- production/admin/src/api/schema.d.ts
    run admin_lockfile git diff --exit-code -- production/admin/package.json production/admin/package-lock.json
    run admin_build npm --prefix production/admin run build
  else echo "FAIL admin npm ci"; status=1; fi
  if [[ "$db_ok" == 1 ]]; then
    run backend bash -c 'cd production/backend && npm test'
  else
    echo "BLOCKED database-backed tests; attempting backend tests without database credentials"
    run backend_without_database env -u DATABASE_URL -u RESTRICTED_ONBOARDING_DATABASE_URL bash -c 'cd production/backend && npm test'
  fi
else echo "FAIL npm ci"; status=1; fi
run adapters node --test production/backend/src/transaction.test.mjs
run financial_rules node --test production/financial-rules/calculator.test.mjs
if [[ -f database/test_migration_plan.py ]]; then
  run migration_tooling bash -c 'cd database && python3 -m unittest discover -p "test_*.py"'
fi
if [[ -f production/backend/scripts/dependency-sbom.mjs ]]; then
  run dependency_inventory node production/backend/scripts/dependency-sbom.mjs --cyclonedx
  run dependency_preflight node production/backend/scripts/dependency-preflight.mjs --require-pinned --audit
fi
exit "$status"
\t' read -r name branch sha; do
    if [[ "$target" == combined-batch1 ]]; then
      case "$name" in BE-21|BE-22|BE-23|BE-24|BE-30) ;; *) continue ;; esac
    fi
    fetch_exact "$branch" "$sha"
    if ! git merge --no-edit --no-ff "$sha"; then
      echo "BLOCKED: integration conflict in $name ($sha)"
      git diff --name-only --diff-filter=U
      git merge --abort
      exit 1
    fi
  done </tmp/shehnat-refs.tsv
else
  row=$(awk -F '\t' -v target="$target" '$1==target{print}' /tmp/shehnat-refs.tsv)
  IFS=$'\t' read -r name branch sha <<< "$row"
  [[ "$name" == "$target" && -n "$sha" ]]
  fetch_exact "$branch" "$sha"
  git checkout --detach "$sha"
fi
echo "SOURCE: $(git rev-parse HEAD)"
node --version
python3 --version
psql --version
ready=0
for i in $(seq 1 60); do
 if pg_isready -h postgres -U postgres -d shehnat_ci; then ready=1; break; fi
 sleep 1
done
[[ "$ready" == 1 ]]
psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -c 'select version(), current_database(), current_user'
status=0
run(){ local label="$1"; shift; echo "=== $label ==="; if "$@"; then echo "PASS $label"; else echo "FAIL $label"; status=1; fi; }
db_ok=0
if bash database/validate.sh; then
  if psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE shehnat_ci_onboarding LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD 'ci-onboarding-only';
GRANT shehnat_api_onboarding,shehnat_api_staff_review,shehnat_api_trade TO shehnat_ci_onboarding;
SQL
  then db_ok=1; echo "PASS fresh migrations, SQL and race checks"; else status=1; fi
else
  echo "FAIL database validation"; status=1
fi
if (cd production/backend && npm ci --no-audit --no-fund); then
  run lockfile git diff --exit-code -- production/backend/package.json production/backend/package-lock.json
  if [[ "$db_ok" == 1 ]]; then
    run backend bash -c 'cd production/backend && npm test'
  else
    echo "BLOCKED database-backed tests; attempting backend tests without database credentials"
    run backend_without_database env -u DATABASE_URL -u RESTRICTED_ONBOARDING_DATABASE_URL bash -c 'cd production/backend && npm test'
  fi
else echo "FAIL npm ci"; status=1; fi
run adapters node --test production/backend/src/transaction.test.mjs
run financial_rules node --test production/financial-rules/calculator.test.mjs
if [[ -f database/test_migration_plan.py ]]; then
  run migration_tooling bash -c 'cd database && python3 -m unittest discover -p "test_*.py"'
fi
if [[ -f production/backend/scripts/dependency-sbom.mjs ]]; then
  run dependency_inventory node production/backend/scripts/dependency-sbom.mjs --cyclonedx
  run dependency_preflight node production/backend/scripts/dependency-preflight.mjs --require-pinned --audit
fi
exit "$status"
