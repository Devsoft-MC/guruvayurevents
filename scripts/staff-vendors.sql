-- Install once after staff-identity.sql. Staff-managed, single-service vendors only.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
    IF current_database() <> 'guruvayurevents_dev' THEN
        RAISE EXCEPTION 'Development database only';
    END IF;
END $$;
SET LOCAL ROLE guruvayurevents_dev_owner;

CREATE FUNCTION local_demo.vendor_actor(stamp uuid)
RETURNS bigint LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT user_id FROM local_demo.staff_directory
    WHERE version=stamp AND is_active AND role_name IN ('Super Admin','Manager')
      AND 'catalog.manage'=ANY(string_to_array(permissions,','))
$$;

CREATE VIEW local_demo.vendor_records AS
 SELECT v.id,v.vendor_name,s.service_name,v.registration_status,v.is_active,
        c.contact_name,c.mobile,c.email,
        concat_ws('-',v.xmin::text,o.xmin::text,c.xmin::text) AS revision
 FROM public.vendors v JOIN public.vendor_service_offerings o ON o.vendor_id=v.id
 JOIN public.services s ON s.id=o.service_id
 LEFT JOIN public.vendor_contacts c ON c.vendor_id=v.id AND c.is_primary
 WHERE s.service_name IN ('Accommodation','Wedding halls','Bridal makeup','Photography','Catering')
 AND (SELECT count(*) FROM public.vendor_service_offerings x WHERE x.vendor_id=v.id)=1;

CREATE FUNCTION local_demo.vendor_list(stamp uuid)
RETURNS TABLE(id bigint, business text, service text, approved boolean, paused boolean,
              contact text, phone text, email text, revision text, history jsonb, assignments jsonb)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT v.id,v.vendor_name::text,v.service_name::text,v.registration_status='Approved' AND v.is_active,
        v.registration_status='Approved' AND NOT v.is_active,coalesce(v.contact_name,'')::text,
        coalesce(v.mobile,'')::text,coalesce(v.email,'')::text,v.revision,
        coalesce((SELECT jsonb_agg(jsonb_build_object('At',a.created_at,'Action',a.action,
            'Reason',a.new_values->>'reason') ORDER BY a.id)
            FROM public.audit_logs a WHERE a.entity_type='local_staff' AND a.entity_id=v.id
            AND a.new_values->>'scope'='vendor'),'[]'),
        coalesce((SELECT jsonb_agg(jsonb_build_object('Reference',coalesce(b.booking_reference,'#'||b.id),
            'Status',coalesce(b.status,'Unknown')) ORDER BY b.id DESC)
            FROM public.booking_assignments ba JOIN public.bookings b ON b.id=ba.booking_id
            WHERE ba.vendor_id=v.id),'[]')
 FROM local_demo.vendor_records v WHERE (SELECT local_demo.vendor_actor(stamp)) IS NOT NULL
 ORDER BY v.id
$$;

CREATE FUNCTION local_demo.vendor_edit(stamp uuid, op text, selected bigint, expected text,
    business text, category text, contact text, phone text, mail text, reason text)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE actor bigint;
        entry local_demo.vendor_records%ROWTYPE;
        saved bigint;
        service_key bigint;
        prior text;
        result text;
BEGIN
    PERFORM pg_advisory_xact_lock(5100,23);
    actor := local_demo.vendor_actor(stamp);
    IF actor IS NULL THEN RETURN -1; END IF;
    IF op NOT IN ('vendor','profile','approve','pause','resume') OR
       category NOT IN ('Accommodation','Wedding halls','Bridal makeup','Photography','Catering')
       OR length(btrim(business)) NOT BETWEEN 1 AND 80 THEN RETURN -2; END IF;
    IF op <> 'vendor' THEN
        SELECT * INTO entry FROM local_demo.vendor_records WHERE id=selected;
        IF NOT FOUND OR entry.revision IS DISTINCT FROM expected OR entry.service_name<>category THEN RETURN -4; END IF;
        prior := CASE WHEN entry.registration_status='Approved' AND NOT entry.is_active THEN 'Paused'
                      ELSE entry.registration_status END;
        saved := selected;
    END IF;
    IF op IN ('vendor','profile') THEN
        IF EXISTS (SELECT FROM public.vendors v WHERE v.id IS DISTINCT FROM saved
                   AND lower(btrim(v.vendor_name))=lower(business)) THEN RETURN -3; END IF;
        IF op='vendor' THEN
            SELECT id INTO STRICT service_key FROM public.services WHERE service_name=category;
            INSERT INTO public.vendors(vendor_name,registration_status,is_active)
            VALUES(business,'Pending',false) RETURNING id INTO saved;
            INSERT INTO public.vendor_service_offerings(vendor_id,service_id,is_active)
            VALUES(saved,service_key,false);
            result := 'Pending';
        ELSE
            UPDATE public.vendors SET vendor_name=business,updated_at=now() WHERE id=saved;
        END IF;
        UPDATE public.vendor_contacts SET contact_name=nullif(contact,''),mobile=nullif(phone,''),
            email=nullif(mail,''),updated_at=now() WHERE vendor_id=saved AND is_primary;
        IF NOT FOUND AND concat(contact,phone,mail)<>'' THEN
            INSERT INTO public.vendor_contacts(vendor_id,contact_name,mobile,email,is_primary)
            VALUES(saved,nullif(contact,''),nullif(phone,''),nullif(mail,''),true);
        END IF;
    ELSE
        result := CASE WHEN op='approve' AND prior='Pending' THEN 'Approved'
                       WHEN op='pause' AND prior='Approved' AND length(btrim(reason)) BETWEEN 1 AND 200 THEN 'Paused'
                       WHEN op='resume' AND prior='Paused' THEN 'Approved' END;
        IF result IS NULL THEN RETURN -2; END IF;
        UPDATE public.vendors SET registration_status='Approved',is_active=result='Approved',updated_at=now() WHERE id=saved;
        UPDATE public.vendor_service_offerings SET is_active=result='Approved',updated_at=now() WHERE vendor_id=saved;
        IF op='approve' THEN
            INSERT INTO public.vendor_verification(vendor_id,reviewed_by,decision,reviewed_at)
            VALUES(saved,actor,'Approved',now());
        END IF;
    END IF;
    IF result IS NOT NULL THEN
        INSERT INTO public.vendor_status_history(vendor_id,previous_status,new_status,changed_by)
        VALUES(saved,prior,result,actor);
    END IF;
    INSERT INTO public.audit_logs(actor_user_id,entity_type,entity_id,action,new_values)
    SELECT actor,'local_staff',saved,op,jsonb_build_object('actor',username,'target','Vendor #'||saved,
           'scope','vendor','reason',reason) FROM local_demo.staff_directory WHERE user_id=actor;
    RETURN saved;
END $$;
REVOKE ALL ON FUNCTION local_demo.vendor_actor(uuid),local_demo.vendor_list(uuid),
 local_demo.vendor_edit(uuid,text,bigint,text,text,text,text,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION local_demo.vendor_list(uuid),
 local_demo.vendor_edit(uuid,text,bigint,text,text,text,text,text,text,text) TO ge_local_demo;
COMMIT;
