-- Run once as the production database administrator. Supply the password via PG_ENQUIRY_SECRET.
\set ON_ERROR_STOP on
\getenv secret PG_ENQUIRY_SECRET
BEGIN;
DO $$ BEGIN
    IF current_database() <> 'guruvayurevents' THEN RAISE EXCEPTION 'Wrong target'; END IF;
END $$;
CREATE ROLE ge_enquiry_web LOGIN PASSWORD :'secret' CONNECTION LIMIT 15;
GRANT CONNECT ON DATABASE guruvayurevents TO ge_enquiry_web;
GRANT USAGE ON SCHEMA public TO ge_enquiry_web;
GRANT SELECT, INSERT(subject,enquiry_text,status), UPDATE(status,updated_at,enquiry_text)
    ON public.customer_enquiries TO ge_enquiry_web;
GRANT USAGE ON SEQUENCE public.customer_enquiries_id_seq TO ge_enquiry_web;
COMMIT;
