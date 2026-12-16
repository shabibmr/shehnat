#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Glob order is sorted, so equal numeric prefixes are adjacent (no associative array: macOS bash 3.2).
prev_n=''; prev_name=''
for f in migrations/*.sql; do
 name=${f##*/}; n=${name%%_*}
 [[ "$n" =~ ^[0-9]{3}$ ]] || { echo "Invalid migration name: $name"; exit 1; }
 if [[ "$n" == "$prev_n" ]]; then
  [[ "$n" == 052 && "$prev_name" == 052_listing_evidence_access.sql && "$name" == 052_treasury_management.sql ]] || { echo "Duplicate migration prefix: $n"; exit 1; }
 fi
 prev_n=$n; prev_name=$name
done
echo 'PASS migration identity validation'
