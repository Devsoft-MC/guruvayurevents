-- Apply after enquiry-bookings.sql on the reviewed database.
\set ON_ERROR_STOP on
BEGIN;
INSERT INTO public.services(service_name,is_active)
SELECT name,true FROM (VALUES ('Flowers'),('Tours'),('Accommodation'),('Wedding halls'),
    ('Bridal makeup'),('Photography'),('Catering')) AS required(name)
WHERE NOT EXISTS (SELECT FROM public.services WHERE service_name=name);
GRANT INSERT(vendor_name,registration_status,is_active),UPDATE(registration_status,is_active,updated_at)
    ON public.vendors TO ge_enquiry_web;
GRANT INSERT(vendor_id,service_id,is_active) ON public.vendor_service_offerings TO ge_enquiry_web;
GRANT SELECT(vendor_id,mobile,is_primary),INSERT(vendor_id,mobile,is_primary)
    ON public.vendor_contacts TO ge_enquiry_web;
GRANT INSERT(entity_type,entity_id,action,new_values) ON public.audit_logs TO ge_enquiry_web;
GRANT SELECT(updated_at),UPDATE(full_name,mobile,updated_at) ON public.customers TO ge_enquiry_web;
GRANT SELECT(updated_at) ON public.vendors TO ge_enquiry_web;
GRANT SELECT(booking_id,details,item_type) ON public.booking_items TO ge_enquiry_web;
GRANT USAGE ON SEQUENCE public.vendors_id_seq,public.vendor_service_offerings_id_seq,
    public.vendor_contacts_id_seq,public.audit_logs_id_seq TO ge_enquiry_web;
COMMIT;
