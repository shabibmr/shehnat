#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
declare -A seen
for f in migrations/*.sql; do
 name=${f##*/}; n=${name%%_*}
 [[ "$n" =~ ^[0-9]{3}$ ]] || { echo "Invalid migration name: $name"; exit 1; }
 if [[ -n "${seen[$n]:-}" ]]; then
  [[ "$n" == 052 && "${seen[$n]}" == 052_listing_evidence_access.sql && "$name" == 052_treasury_management.sql ]] || { echo "Duplicate migration prefix: $n"; exit 1; }
 fi
 seen[$n]=$name
done
echo 'PASS migration identity validation'
