#!/usr/bin/env bash
# Run from the repository root. The stopped cluster is retained for inspection.
set -eu
tmp=$(mktemp -d /tmp/ge-db.XXXXXX)
echo "$tmp"
initdb -D "$tmp/db" -A trust --locale=C -E UTF8 > "$tmp/init.log"
pg_ctl -D "$tmp/db" -l "$tmp/server.log" -o "-k $tmp -h ''" -w start
trap 'pg_ctl -D "$tmp/db" -m fast -w stop' EXIT
psql -X -h "$tmp" -d postgres -v ON_ERROR_STOP=1 -q -f docs/database/schema.sql
psql -X -h "$tmp" -d postgres -v ON_ERROR_STOP=1 -q -f tests/database/inventory.sql
local_query() { psql -X -h "$tmp" -d postgres -v ON_ERROR_STOP=1 -Atq -c "$1"; }
psql -X -h "$tmp" -d postgres -v ON_ERROR_STOP=1 -q <<SQL &
BEGIN;
SELECT reserve_accommodation_rooms(1,'2030-01-01','2030-01-03',2);
\! touch "$tmp/reserved"
SELECT pg_sleep(1);
COMMIT;
SQL
pid=$!
for attempt in {1..100}; do
  if [ -f "$tmp/reserved" ]; then break; fi
  sleep 0.05
done
test -f "$tmp/reserved"
if local_query "SELECT reserve_accommodation_rooms(1,'2030-01-01','2030-01-03',1)" 2>"$tmp/error"; then exit 1; fi
wait "$pid"
grep 'Insufficient availability' "$tmp/error"
test "$(local_query 'select sum(available_rooms) from accommodation_room_availability')" = 0
