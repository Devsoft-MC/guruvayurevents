-- Optional grants after production-enquiries.sql. Run only on the reviewed target.
\set ON_ERROR_STOP on
BEGIN;
GRANT UPDATE(customer_id) ON public.customer_enquiries TO ge_enquiry_web;
GRANT SELECT(id,full_name,mobile,is_active), INSERT(full_name,mobile) ON public.customers TO ge_enquiry_web;
GRANT SELECT(id,service_name,is_active) ON public.services TO ge_enquiry_web;
GRANT SELECT(service_id,vendor_id,is_active) ON public.vendor_service_offerings TO ge_enquiry_web;
GRANT SELECT(id,vendor_name,is_active,registration_status) ON public.vendors TO ge_enquiry_web;
GRANT SELECT(id,booking_reference,customer_id,status), INSERT(booking_reference,customer_id,status,currency_code),
    UPDATE(status,updated_at) ON public.bookings TO ge_enquiry_web;
GRANT INSERT(booking_id,service_id,item_type,quantity,details) ON public.booking_items TO ge_enquiry_web;
GRANT SELECT(booking_id), INSERT(booking_id,vendor_id,status), UPDATE(status,updated_at)
    ON public.booking_assignments TO ge_enquiry_web;
GRANT USAGE ON SEQUENCE public.customers_id_seq, public.bookings_id_seq, public.booking_items_id_seq,
    public.booking_assignments_id_seq TO ge_enquiry_web;
COMMIT;
