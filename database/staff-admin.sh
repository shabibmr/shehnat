#!/usr/bin/env bash
set -euo pipefail
: "${DATABASE_URL:?Use a separately authorized migration/operator connection; never the API login}"
: "${OWNER_ID:?Existing active owner UUID}"
: "${REASON:?Auditable operator reason}"
case "${1:-}" in
 provision)
  : "${FIREBASE_PROJECT_ID:?Expected Firebase project}" "${FIREBASE_UID:?Verified Firebase UID}" "${STAFF_EMAIL:?Verified Firebase email}" "${STAFF_ROLE:?owner/reviewer/operations/finance}"
  psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -v actor="$OWNER_ID" -v issuer="https://securetoken.google.com/$FIREBASE_PROJECT_ID" -v subject="$FIREBASE_UID" -v email="$STAFF_EMAIL" -v role="$STAFF_ROLE" -v reason="$REASON" <<'SQL'
SELECT public.iam_provision_staff(:'actor'::uuid,:'issuer',:'subject',:'email',:'role',:'reason') AS staff_id;
SQL
 ;;
 provision-named)
  : "${FIREBASE_PROJECT_ID:?Expected Firebase project}" "${FIREBASE_UID:?Verified Firebase UID}" "${STAFF_EMAIL:?Verified Firebase email}" "${STAFF_ROLE:?owner/reviewer/operations/finance}" "${STAFF_DISPLAY_NAME:?Verified display name}"
  psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -v actor="$OWNER_ID" -v issuer="https://securetoken.google.com/$FIREBASE_PROJECT_ID" -v subject="$FIREBASE_UID" -v email="$STAFF_EMAIL" -v role="$STAFF_ROLE" -v name="$STAFF_DISPLAY_NAME" -v reason="$REASON" <<'SQL'
SELECT public.iam_provision_named_staff(:'actor'::uuid,:'issuer',:'subject',:'email',:'role',:'name',:'reason') AS staff;
SQL
 ;;
 suspend|activate)
  : "${STAFF_ID:?Target staff UUID}" "${STAFF_VERSION:?Current version}"
  status=suspended; [[ "$1" == activate ]] && status=active
  psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -v actor="$OWNER_ID" -v target="$STAFF_ID" -v version="$STAFF_VERSION" -v status="$status" -v reason="$REASON" <<'SQL'
SELECT public.owner_staff_manage(:'actor'::uuid,:'target'::uuid,:'version'::integer,'status',:'status',:'reason') AS staff;
SQL
 ;;
 *) echo 'Usage: bash database/staff-admin.sh provision|provision-named|suspend|activate' >&2; exit 2;;
esac
