-- One-time installation by the cluster administrator after seed-demo.py.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
    IF current_database() <> 'guruvayurevents_dev' THEN
        RAISE EXCEPTION 'Development database only';
    END IF;
END $$;
CREATE ROLE ge_local_demo NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE CONNECTION LIMIT 4;
SET LOCAL ROLE guruvayurevents_dev_owner;
CREATE SCHEMA local_demo;
CREATE TABLE local_demo.state (
    section text PRIMARY KEY CHECK (section IN ('business','staff')),
    revision bigint NOT NULL DEFAULT 1,
    payload jsonb NOT NULL CHECK (jsonb_typeof(payload) = 'object')
);

-- The reviewed fixture uses sequential vendor and room IDs. Do not infer mappings for other imports.
INSERT INTO local_demo.state(section,payload)
SELECT 'business', jsonb_build_object(
    'Vendors', (SELECT jsonb_agg(jsonb_build_object(
        'Id',v.id,'Name',v.vendor_name,'Service',s.service_name,
        'Approved',v.registration_status='Approved','Paused',v.registration_status='Approved' AND NOT v.is_active
    ) ORDER BY v.id) FROM public.vendors v
      JOIN public.vendor_service_offerings o ON o.vendor_id=v.id
      JOIN public.services s ON s.id=o.service_id),
    'Rooms', (SELECT jsonb_agg(jsonb_build_object(
        'Id',r.room_type_id,'VendorId',p.vendor_id,'Property',p.property_name,
        'Type',r.room_type_name,'Quantity',r.total_rooms,'Rate',r.base_price::int
    ) ORDER BY r.room_type_id) FROM public.accommodation_room_type r
      JOIN public.accommodation_property p ON p.property_id=r.property_id),
    'Stays', (SELECT jsonb_agg(details ORDER BY id) FROM public.booking_items WHERE item_type='stay'),
    'Requests', (SELECT jsonb_agg(details ORDER BY id) FROM public.booking_items WHERE item_type<>'stay')
);
DO $$
DECLARE d jsonb := (SELECT payload FROM local_demo.state WHERE section='business');
BEGIN
    IF jsonb_array_length(d->'Vendors') IS DISTINCT FROM 20
       OR jsonb_array_length(d->'Rooms') IS DISTINCT FROM 20
       OR jsonb_array_length(d->'Stays') IS DISTINCT FROM 21
       OR jsonb_array_length(d->'Requests') IS DISTINCT FROM 120
       OR EXISTS (SELECT FROM jsonb_array_elements(d->'Stays') s WHERE NOT EXISTS
          (SELECT FROM jsonb_array_elements(d->'Rooms') r WHERE r->>'Id'=s->>'RoomId')) THEN
        RAISE EXCEPTION 'Expected the verified development fixture';
    END IF;
END $$;
INSERT INTO local_demo.state(section,payload) VALUES ('staff','{"Accounts":[],"Events":[]}');
GRANT CONNECT ON DATABASE guruvayurevents_dev TO ge_local_demo;
GRANT USAGE ON SCHEMA local_demo TO ge_local_demo;
GRANT SELECT, UPDATE(payload, revision) ON local_demo.state TO ge_local_demo;
COMMIT;
