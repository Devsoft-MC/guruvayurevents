-- Run after staff-customers.sql on the development database.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
    IF current_database() <> 'guruvayurevents_dev' THEN
        RAISE EXCEPTION 'Development database only';
    END IF;
END $$;
SET LOCAL ROLE guruvayurevents_dev_owner;

CREATE OR REPLACE FUNCTION local_demo.enquiry_submit(payload text)
RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog AS $$
    INSERT INTO public.customer_enquiries(subject,enquiry_text,status)
    VALUES ('Web enquiry v1',payload,'New')
$$;

CREATE OR REPLACE FUNCTION local_demo.enquiry_list(stamp uuid, stage text, skip_rows bigint)
RETURNS TABLE(id bigint, payload text, stage_name text, revision text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT e.id,e.enquiry_text,e.status::text,e.xmin::text
    FROM public.customer_enquiries e
    WHERE (SELECT local_demo.customer_actor(stamp)) IS NOT NULL
      AND e.subject='Web enquiry v1' AND (stage='' OR e.status=stage)
    ORDER BY e.id DESC LIMIT 26 OFFSET skip_rows
$$;

CREATE OR REPLACE FUNCTION local_demo.enquiry_change(stamp uuid, target bigint, revision text,
    stage text, assigned text, note text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE actor bigint := local_demo.customer_actor(stamp);
BEGIN
    IF actor IS NULL OR stage NOT IN ('New','Contacted','Quotation Shared','Confirmed','Completed','Cancelled')
        OR length(note)>1500 OR (assigned<>'' AND NOT EXISTS (
            SELECT FROM local_demo.staff_directory d WHERE d.username=assigned
            AND local_demo.customer_actor(d.version) IS NOT NULL)) THEN RETURN false; END IF;
    UPDATE public.customer_enquiries e SET status=stage, updated_at=now(),
        enquiry_text=jsonb_set(e.enquiry_text::jsonb,'{History}',
            (e.enquiry_text::jsonb->'History') || jsonb_build_object(
            'At',now(),'Actor',(SELECT username FROM local_demo.staff_directory WHERE user_id=actor),
            'Status',stage,'Assigned',assigned,'Note',note))::text
    WHERE e.id=target AND e.subject='Web enquiry v1' AND e.xmin::text=revision;
    IF NOT FOUND THEN RETURN false; END IF;
    INSERT INTO public.audit_logs(actor_user_id,entity_type,entity_id,action,new_values)
        VALUES(actor,'customer_enquiry',target,'Enquiry updated',jsonb_build_object('status',stage,'assigned',assigned));
    RETURN true;
END $$;

REVOKE ALL ON FUNCTION local_demo.enquiry_submit(text), local_demo.enquiry_list(uuid,text,bigint),
    local_demo.enquiry_change(uuid,bigint,text,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION local_demo.enquiry_submit(text), local_demo.enquiry_list(uuid,text,bigint),
    local_demo.enquiry_change(uuid,bigint,text,text,text,text) TO ge_local_demo;
COMMIT;
