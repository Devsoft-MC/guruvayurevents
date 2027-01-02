#!/bin/bash
# Run against a fresh, private PostgreSQL cluster and loopback web process.
set -euo pipefail
cd "$(dirname "$0")/../.."
dotnet build src/GuruvayurEvents.Web -c Release --no-restore
work=$(mktemp -d /tmp/ge-booking.XXXXXXXX)
export PGHOST="$work" PGDATABASE=postgres PGPORT=5432
unset PGHOSTADDR PGSERVICE PGUSER
cleanup() {
    if [[ -n ${web:-} ]]; then kill "$web" 2>/dev/null || true; wait "$web" || true; fi
    pg_ctl -D "$work/db" -m fast stop >/dev/null || true
    rm -rf "$work"
}
trap cleanup EXIT
initdb -D "$work/db" -A trust --no-locale -E UTF8 >/dev/null
pg_ctl -D "$work/db" -l "$work/server.log" -o "-k $work -h ''" start
psql -X -v ON_ERROR_STOP=1 -qf docs/database/schema.sql
psql -X -v ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE ge_enquiry_web LOGIN;
GRANT SELECT,INSERT(subject,enquiry_text,status),UPDATE(status,updated_at,enquiry_text)
    ON public.customer_enquiries TO ge_enquiry_web;
INSERT INTO services(service_name) VALUES ('Flowers'),('Accommodation');
INSERT INTO vendors(vendor_name,registration_status,is_active)
    VALUES ('Test stay','Approved',true),('Paused stay','Approved',false);
INSERT INTO vendor_service_offerings(vendor_id,service_id) VALUES (1,2),(2,2);
\i scripts/enquiry-bookings.sql
\i scripts/operations.sql
SQL
export Enquiries__Owner=admin Enquiries__TeamDirectory="$work"
export Enquiries__Enabled=true Enquiries__Bookings=true Enquiries__BookingStaff__0=admin
password=$(openssl rand -hex 16)
hash=$(printf '%s' "$password" | python3 -c '
import hashlib,base64,struct,sys,os
salt=os.urandom(16)
key=hashlib.pbkdf2_hmac("sha512",sys.stdin.buffer.read(),salt,100000)
print(base64.b64encode(struct.pack(">BIII",1,2,100000,16)+salt+key).decode())')
export Enquiries__Staff__admin="$hash" Enquiries__Staff__viewer="$hash"
export ConnectionStrings__Enquiries="Host=$work;Database=postgres;Username=ge_enquiry_web"
export ASPNETCORE_ENVIRONMENT=Production DOTNET_ENVIRONMENT=Production
(
    cd src/GuruvayurEvents.Web
    exec dotnet bin/Release/net10.0/GuruvayurEvents.Web.dll --urls http://127.0.0.1:4120
) >"$work/web.log" 2>&1 &
web=$!
for attempt in {1..50}; do
    if grep -q 'Application started' "$work/web.log"; then break; fi
    sleep .2
done
grep -q 'Application started' "$work/web.log" && kill -0 "$web" || { tail "$work/web.log"; exit 1; }
printf '%s\n' "$password" | python3 tests/demo/enquiry_release.py --bookings || { tail -40 "$work/web.log"; exit 1; }
test "$(psql -XAtc "SELECT count(*),count(DISTINCT customer_id),count(*) FILTER (WHERE status='Completed') FROM bookings")" = '2|1|1'
test "$(psql -XAtc 'SELECT count(*) FROM booking_items')" = 3
test "$(psql -XAtc 'SELECT status FROM booking_assignments')" = Cancelled
test "$(psql -XAtc 'SELECT count(*) FROM customers')" = 1
echo 'Booking database checks passed'
