-- Install after staff-identity.sql. No changes to public table definitions.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
    IF current_database() <> 'guruvayurevents_dev' THEN
        RAISE EXCEPTION 'Development database only';
    END IF;
END $$;
SET LOCAL ROLE guruvayurevents_dev_owner;

CREATE FUNCTION local_demo.customer_actor(stamp uuid)
RETURNS bigint LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT user_id FROM local_demo.staff_directory
    WHERE version=stamp AND is_active AND role_name IN ('Super Admin','Manager','Booking Staff')
      AND 'bookings.manage'=ANY(string_to_array(permissions,','))
$$;

CREATE FUNCTION local_demo.customer_list(stamp uuid, selected bigint, term text, digits text, skip_rows bigint)
RETURNS TABLE(id bigint, full_name text, mobile text, email text, revision text, bookings bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT c.id,c.full_name::text,coalesce(c.mobile,'')::text,coalesce(c.email,'')::text,c.xmin::text,
           (SELECT count(*) FROM public.bookings b WHERE b.customer_id=c.id)
    FROM public.customers c
    WHERE (SELECT local_demo.customer_actor(stamp)) IS NOT NULL
      AND (selected=0 OR c.id=selected)
      AND (term='' OR strpos(lower(c.full_name),lower(term))>0 OR lower(c.email)=lower(term) OR
           (digits<>'' AND strpos(regexp_replace(c.mobile,'[^0-9]','','g'),digits)>0))
    ORDER BY c.id DESC LIMIT 26 OFFSET skip_rows
$$;

CREATE FUNCTION local_demo.customer_history(stamp uuid, selected bigint)
RETURNS TABLE(reference text, status text, amount numeric, currency text, services text, created timestamptz)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT coalesce(b.booking_reference,'#'||b.id)::text,coalesce(b.status,'Unknown')::text,
           b.total_amount,coalesce(b.currency_code,'')::text,
           coalesce((SELECT string_agg(i.item_type,', ' ORDER BY i.id)
                     FROM public.booking_items i WHERE i.booking_id=b.id),'Booking'),b.created_at
    FROM public.bookings b WHERE b.customer_id=selected AND (SELECT local_demo.customer_actor(stamp)) IS NOT NULL
    ORDER BY b.created_at DESC,b.id DESC
$$;

CREATE FUNCTION local_demo.customer_save(stamp uuid, selected bigint, expected text, customer_name text,
                                         phone text, mail text)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE actor bigint;
        saved bigint;
BEGIN
    -- Serialize directory edits, including concurrent attempts to register the same number.
    PERFORM pg_advisory_xact_lock(5100,22);
    actor := local_demo.customer_actor(stamp);
    IF actor IS NULL THEN RETURN -1; END IF;
    IF customer_name IS NULL OR btrim(customer_name)='' OR phone IS NULL
       OR phone !~ '^[+][1-9][0-9]{7,14}$' THEN RETURN -2; END IF;
    IF EXISTS (SELECT FROM public.customers c WHERE c.id<>selected AND
        (regexp_replace(c.mobile,'[^0-9]','','g') IN (substr(phone,2),
          CASE WHEN phone LIKE '+91%' THEN substr(phone,4) END)
         OR (mail<>'' AND lower(btrim(c.email))=lower(mail)))) THEN RETURN -3; END IF;
    IF selected=0 THEN
        INSERT INTO public.customers(full_name,mobile,email)
        VALUES(customer_name,phone,nullif(mail,'')) RETURNING id INTO saved;
    ELSE
        UPDATE public.customers SET full_name=customer_name,mobile=phone,email=nullif(mail,''),updated_at=now()
        WHERE id=selected AND xmin::text=expected RETURNING id INTO saved;
        IF NOT FOUND THEN RETURN -4; END IF;
    END IF;
    INSERT INTO public.audit_logs(actor_user_id,entity_type,entity_id,action,new_values)
    SELECT actor,'local_staff',saved,CASE WHEN selected=0 THEN 'Customer created' ELSE 'Customer updated' END,
           jsonb_build_object('actor',username,'target','Customer #'||saved)
    FROM local_demo.staff_directory WHERE user_id=actor;
    RETURN saved;
END $$;
REVOKE ALL ON FUNCTION local_demo.customer_actor(uuid),local_demo.customer_list(uuid,bigint,text,text,bigint),
 local_demo.customer_history(uuid,bigint),local_demo.customer_save(uuid,bigint,text,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION local_demo.customer_list(uuid,bigint,text,text,bigint),
 local_demo.customer_history(uuid,bigint),local_demo.customer_save(uuid,bigint,text,text,text,text) TO ge_local_demo;
COMMIT;
