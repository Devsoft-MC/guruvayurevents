#!/usr/bin/env bash
# Start the development web app with its own loopback-only SSH tunnel.
set -euo pipefail
cd "$(dirname "$0")/.."
export LocalDemo__Passfile="$PWD/artifacts/ge-dev.pgpass"
test -s "$LocalDemo__Passfile" || { echo 'Missing private artifacts/ge-dev.pgpass' >&2; exit 1; }
setting() { sed -n "s/^$1=//p" .env | tr -d "\"'\r"; }
server="$(setting SSH_USER)@$(setting SERVER_IPV4)"
options=(-p "$(setting SSH_PORT)" -o StrictHostKeyChecking=yes -o BatchMode=yes -o ConnectTimeout=8)
ip=$(ssh "${options[@]}" "$server" "docker inspect -f '{{(index .NetworkSettings.Networks \"guruvayurevents_data\").IPAddress}}' guruvayurevents-database-1")
[[ $ip =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Missing database address" >&2; exit 1; }
dir=$(mktemp -d /tmp/ge-forward.XXXXXX)
cleanup() {
    if [[ -S $dir/socket ]]; then
        ssh "${options[@]}" -S "$dir/socket" -O exit "$server" || true
    fi
    rmdir "$dir" || true
}
trap cleanup EXIT
ssh "${options[@]}" -M -S "$dir/socket" -fN -o ExitOnForwardFailure=yes \
    -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -L "127.0.0.1:15432:$ip:5432" "$server"
if [[ ${1:-} == --check ]]; then
    PGPASSFILE="$LocalDemo__Passfile" psql -X -w -h 127.0.0.1 -p 15432 -U ge_local_demo \
        -d guruvayurevents_dev -v ON_ERROR_STOP=1 <<'SQL'
BEGIN;
SELECT current_database(), current_user, section, revision,
       jsonb_array_length(payload->'Vendors') AS vendors, jsonb_array_length(payload->'Rooms') AS rooms,
       jsonb_array_length(payload->'Stays') AS stays, jsonb_array_length(payload->'Requests') AS requests
FROM local_demo.state;
UPDATE local_demo.state SET revision=revision+1 WHERE section='business' RETURNING revision;
ROLLBACK;
SQL
    exit
fi
export DOTNET_ENVIRONMENT=Development ASPNETCORE_ENVIRONMENT=Development DOTNET_ROLL_FORWARD=Major
export LocalDemo__Enabled=true LocalDemo__Postgres=true
cd src/GuruvayurEvents.Web
dotnet bin/Release/net10.0/GuruvayurEvents.Web.dll
