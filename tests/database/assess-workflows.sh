#!/usr/bin/env bash
# Probe ONLY a new, private restore. No connection string or existing database is accepted.
set -euo pipefail
cd "$(dirname "$0")/../.."
unset PGHOST PGHOSTADDR PGSERVICE PGSERVICEFILE PGPORT PGUSER PGDATABASE PGOPTIONS
tmp=$(mktemp -d /tmp/ge-workflows.XXXXXX)
echo "Isolated cluster: $tmp"
initdb -D "$tmp/db" -A trust --locale=C -E UTF8 > "$tmp/init.log"
pg_ctl -D "$tmp/db" -l "$tmp/server.log" -o "-k $tmp -h ''" -w start
trap 'pg_ctl -D "$tmp/db" -m fast -w stop' EXIT
db=(psql -X -h "$tmp" -d postgres -v ON_ERROR_STOP=1 -q)
"${db[@]}" -f docs/database/schema.sql
"${db[@]}" <<'SQL'
BEGIN;
DO $probe$
DECLARE
    account bigint; role_key bigint; venue bigint;
    first_booking bigint; second_booking bigint; item bigint; payment bigint;
    first_property bigint; second_property bigint; room bigint; unit bigint; guest bigint; stay bigint;
BEGIN
    INSERT INTO identity_users(email) VALUES ('sample@example.test') RETURNING id INTO account;
    INSERT INTO identity_roles(role_name) VALUES ('Sample') RETURNING id INTO role_key;
    INSERT INTO identity_user_roles(user_id,role_id) VALUES (account,role_key),(account,role_key);
    RAISE NOTICE 'G1 accepted duplicate role membership';
    INSERT INTO bookings DEFAULT VALUES RETURNING id INTO first_booking;
    INSERT INTO bookings DEFAULT VALUES RETURNING id INTO second_booking;
    INSERT INTO booking_items DEFAULT VALUES;
    RAISE NOTICE 'G2 accepted two reference-free bookings and an item without a parent';
    INSERT INTO booking_items(booking_id,quantity,unit_price,line_total)
      VALUES (first_booking,2,100,1) RETURNING id INTO item;
    RAISE NOTICE 'G3 accepted a line total inconsistent with quantity times price';
    INSERT INTO payment_records(booking_id,amount) VALUES (second_booking,100) RETURNING id INTO payment;
    INSERT INTO payment_allocations(payment_id,booking_id,booking_item_id,allocated_amount)
      VALUES (payment,second_booking,item,50);
    RAISE NOTICE 'G4 accepted an allocation against a different booking''s item';
    INSERT INTO payment_allocations(payment_id,booking_id,allocated_amount)
      VALUES (payment,second_booking,100),(payment,second_booking,100);
    RAISE NOTICE 'G5 accepted allocations exceeding the payment';
    INSERT INTO event_venue_spaces(space_name) VALUES ('Sample') RETURNING id INTO venue;
    INSERT INTO event_schedules(venue_space_id,starts_at,ends_at) VALUES
      (venue,'2030-01-01 06:00+05:30','2030-01-01 13:00+05:30'),
      (venue,'2030-01-01 06:00+05:30','2030-01-01 22:00+05:30');
    RAISE NOTICE 'G6 accepted morning and full-day schedules for the same space';

    INSERT INTO accommodation_property(property_name) VALUES ('A') RETURNING property_id INTO first_property;
    INSERT INTO accommodation_property(property_name) VALUES ('B') RETURNING property_id INTO second_property;
    INSERT INTO accommodation_room_type(property_id,room_type_name)
      VALUES (first_property,'Sample') RETURNING room_type_id INTO room;
    INSERT INTO accommodation_room_availability(property_id,room_type_id,availability_date)
      VALUES (second_property,room,'2030-01-01');
    RAISE NOTICE 'G7 accepted inventory for the wrong property';
    BEGIN
        INSERT INTO accommodation_guest(guest_name,email) VALUES ('Sample','guest@example.test');
        RAISE EXCEPTION 'Recheck assessment: mobile requirement changed';
    EXCEPTION WHEN not_null_violation THEN
        RAISE NOTICE 'C1 rejected an email-only accommodation guest';
    END;
    INSERT INTO accommodation_guest(guest_name,mobile_number) VALUES ('Sample','0000000000') RETURNING guest_id INTO guest;
    INSERT INTO accommodation_unit(property_id,unit_name) VALUES (first_property,'Sample') RETURNING unit_id INTO unit;
    INSERT INTO accommodation_booking(guest_id,property_id,check_in_date,check_out_date)
      VALUES (guest,first_property,'2030-01-01','2030-01-03') RETURNING booking_id INTO stay;
    INSERT INTO accommodation_booking_allocation(booking_id,unit_id,allocation_start,allocation_end,allocation_status)
      VALUES (stay,unit,'2030-01-01','2030-01-03','Confirmed');
    BEGIN
        INSERT INTO accommodation_booking_allocation(booking_id,unit_id,allocation_start,allocation_end,allocation_status)
          VALUES (stay,unit,'2030-01-02','2030-01-03','Held');
        RAISE EXCEPTION 'Recheck assessment: expected overlap exclusion';
    EXCEPTION WHEN exclusion_violation THEN
        RAISE NOTICE 'C2 rejected a conflicting held unit';
    END;
    INSERT INTO accommodation_booking_allocation(booking_id,unit_id,allocation_start,allocation_end,allocation_status,allocated_quantity)
      VALUES (stay,unit,'2030-01-02','2030-01-03',NULL,NULL);
    RAISE NOTICE 'G8 accepted overlapping unit allocation with null status and quantity';
END
$probe$;
ROLLBACK;
SQL
