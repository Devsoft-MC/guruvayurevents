#!/usr/bin/env bash
# Run from the repository root. The stopped cluster is retained for inspection.
set -euo pipefail
tmp=$(mktemp -d /tmp/ge-db.XXXXXX)
echo "$tmp"
initdb -D "$tmp/db" -A trust --locale=C -E UTF8 > "$tmp/init.log"
pg_ctl -D "$tmp/db" -l "$tmp/server.log" -o "-k $tmp -h ''" -w start
trap 'pg_ctl -D "$tmp/db" -m fast -w stop' EXIT
psql -X -h "$tmp" -d postgres -v ON_ERROR_STOP=1 -q -f docs/database/schema.sql
export GE_TEST_SOCKET="$tmp"
dotnet test GuruvayurEvents.slnx -c Release --no-build -m:1
dotnet ef migrations script 0 ExistingSchemaBaseline --idempotent \
  --project src/GuruvayurEvents.Infrastructure --no-build --configuration Release -o "$tmp/baseline.sql"

# Ignore the per-dump random psql guard token and the new EF bookkeeping table.
dump_application_schema() {
  pg_dump -h "$tmp" -d postgres --schema-only --no-owner --no-acl \
    --exclude-table='public."__EFMigrationsHistory"' | grep -Ev '^\\(un)?restrict '
}
dump_application_schema > "$tmp/before.sql"
for pass in 1 2; do
  psql -X -h "$tmp" -d postgres -v ON_ERROR_STOP=1 -q -f "$tmp/baseline.sql"
  dump_application_schema > "$tmp/after.sql"
  diff -u "$tmp/before.sql" "$tmp/after.sql"
  test "$(psql -X -h "$tmp" -d postgres -Atqc 'SELECT count(*) FROM "__EFMigrationsHistory"')" = 1
  echo "Pass $pass preserved the application schema and recorded one migration."
done
