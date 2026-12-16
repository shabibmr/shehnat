#!/usr/bin/env bash
# Validate actual Compose rendering with fake values; no containers are started.
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export STAGING_ENV_FILE="$tmp/staging.env"
umask 077
cat > "$STAGING_ENV_FILE" <<'ENV'
DATABASE_URL=postgresql://shehnat_api.txrbbjsksexhoyqcmjsp:fake@aws-0-ap-south-1.pooler.supabase.com:5432/postgres?sslmode=verify-full
OIDC_ISSUER=https://securetoken.google.com/shehnat-staging
OIDC_AUDIENCE=shehnat-staging
OIDC_JWKS_URL=https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com
FIREBASE_API_KEY=synthetic
FIREBASE_PROJECT_ID=shehnat-staging
KYC_ENCRYPTION_KEY_HEX=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
KYC_ENCRYPTION_KEY_ID=staging-v1
REQUIRE_STAFF_MFA=true
STAGING_PORT=18080
ENV
unset STAGING_PORT FIREBASE_API_KEY FIREBASE_PROJECT_ID
dc=(docker compose --project-name shehnat-staging --env-file "$STAGING_ENV_FILE" -f compose.yml)
"${dc[@]}" config --format json | node compose-preflight.mjs
if STAGING_PORT=18081 "${dc[@]}" config --format json | node compose-preflight.mjs; then
  echo 'Unexpectedly accepted override of staging port'; exit 1
fi
echo 'Actual Compose rendering and unsafe override rejection passed'
