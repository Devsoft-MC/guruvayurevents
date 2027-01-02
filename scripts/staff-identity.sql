-- One-time development installation. No production schema changes.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
    IF current_database() <> 'guruvayurevents_dev' THEN
        RAISE EXCEPTION 'Development database only';
    END IF;
END $$;
SET LOCAL ROLE guruvayurevents_dev_owner;
LOCK TABLE local_demo.state IN SHARE ROW EXCLUSIVE MODE;
DO $$ BEGIN
    IF NOT EXISTS (SELECT FROM local_demo.state WHERE section='staff'
                   AND payload='{"Accounts":[],"Events":[]}'::jsonb)
       OR EXISTS (SELECT FROM public.identity_users) THEN
        RAISE EXCEPTION 'Existing accounts or history require migration review';
    END IF;
END $$;

INSERT INTO public.identity_roles(role_name) VALUES
 ('Super Admin'), ('Manager'), ('Booking Staff'), ('Accountant');
INSERT INTO public.identity_permissions(permission_code) VALUES
 ('staff.manage'), ('bookings.manage'), ('catalog.manage'), ('payments.record');
INSERT INTO public.identity_role_permissions(role_id,permission_id)
 SELECT r.id,p.id FROM public.identity_roles r CROSS JOIN public.identity_permissions p
 WHERE (r.role_name='Super Admin' AND p.permission_code IN
       ('staff.manage','bookings.manage','catalog.manage','payments.record'))
    OR (r.role_name='Manager' AND p.permission_code IN ('bookings.manage','catalog.manage'))
    OR (r.role_name='Booking Staff' AND p.permission_code='bookings.manage')
    OR (r.role_name='Accountant' AND p.permission_code='payments.record');

CREATE TABLE local_demo.staff_keys (
 username text PRIMARY KEY CHECK (username COLLATE "C" ~ '^[a-z0-9._-]{3,40}$'),
 user_id bigint UNIQUE NOT NULL REFERENCES public.identity_users(id),
 version uuid UNIQUE NOT NULL,
 is_owner boolean NOT NULL
);
CREATE UNIQUE INDEX staff_single_owner ON local_demo.staff_keys(is_owner) WHERE is_owner;
CREATE VIEW local_demo.staff_directory AS
 SELECT k.username,k.user_id,k.version,k.is_owner,u.password_hash,u.is_active,r.role_name,
   (SELECT string_agg(p.permission_code,',' ORDER BY p.permission_code COLLATE "C")
    FROM public.identity_role_permissions rp JOIN public.identity_permissions p ON p.id=rp.permission_id
    WHERE rp.role_id=r.id) AS permissions
 FROM local_demo.staff_keys k JOIN public.identity_users u ON u.id=k.user_id
 JOIN public.identity_user_roles ur ON ur.user_id=k.user_id
 JOIN public.identity_roles r ON r.id=ur.role_id
 WHERE k.is_owner=(r.role_name='Super Admin')
 AND (SELECT count(*) FROM public.identity_user_roles x WHERE x.user_id=k.user_id)=1;
CREATE VIEW local_demo.staff_activity AS
 SELECT created_at, new_values->>'actor' AS actor, action, new_values->>'target' AS target
 FROM public.audit_logs WHERE entity_type='local_staff' ORDER BY id DESC LIMIT 50;

CREATE FUNCTION local_demo.staff_change(actor_version uuid, login text, previous uuid, stamp uuid,
    assigned text, encoded text, enabled boolean, description text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE actor local_demo.staff_directory%ROWTYPE;
        target_id bigint;
        assigned_id bigint;
BEGIN
    PERFORM pg_advisory_xact_lock(5100, 21);
    SELECT * INTO actor FROM local_demo.staff_directory WHERE version=actor_version AND is_active;
    IF actor_version IS NULL THEN
        IF assigned <> 'Super Admin' OR previous IS NOT NULL OR NOT enabled
           OR EXISTS (SELECT FROM local_demo.staff_keys WHERE is_owner) THEN RETURN false; END IF;
    ELSIF actor.user_id IS NULL OR (NOT actor.is_owner AND
          (actor.username<>login OR actor.role_name<>assigned OR previous IS DISTINCT FROM actor.version OR NOT enabled))
          OR (assigned='Super Admin' AND (previous IS DISTINCT FROM actor.version OR NOT enabled)) THEN
        RETURN false;
    END IF;
    SELECT id INTO STRICT assigned_id FROM public.identity_roles WHERE role_name=assigned
        AND role_name IN ('Super Admin','Manager','Booking Staff','Accountant');
    IF previous IS NULL THEN
        IF EXISTS (SELECT FROM local_demo.staff_keys WHERE username=login) THEN RETURN false; END IF;
        INSERT INTO public.identity_users(display_name,password_hash,is_active)
            VALUES(login,encoded,enabled) RETURNING id INTO target_id;
        INSERT INTO local_demo.staff_keys VALUES(login,target_id,stamp,assigned='Super Admin');
        INSERT INTO public.identity_user_roles(user_id,role_id) VALUES(target_id,assigned_id);
    ELSE
        UPDATE local_demo.staff_keys SET version=stamp
            WHERE username=login AND version=previous AND is_owner=(assigned='Super Admin')
            RETURNING user_id INTO target_id;
        IF NOT FOUND THEN RETURN false; END IF;
        UPDATE public.identity_users SET password_hash=encoded,is_active=enabled,updated_at=now() WHERE id=target_id;
        UPDATE public.identity_user_roles SET role_id=assigned_id,updated_at=now() WHERE user_id=target_id;
    END IF;
    INSERT INTO public.audit_logs(actor_user_id,entity_type,entity_id,action,new_values)
        VALUES(coalesce(actor.user_id,target_id),'local_staff',target_id,description,
               jsonb_build_object('actor',coalesce(actor.username,login),'target',login));
    RETURN true;
END $$;

CREATE FUNCTION local_demo.staff_event(stamp uuid, operation text, detail text, authenticated boolean)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE person local_demo.staff_directory%ROWTYPE;
BEGIN
    SELECT * INTO person FROM local_demo.staff_directory WHERE version=stamp;
    IF authenticated IS NOT NULL THEN
        authenticated := authenticated AND coalesce(person.is_active,false);
        INSERT INTO public.identity_login_history(user_id,succeeded,occurred_at)
            VALUES(person.user_id,authenticated,now());
        IF NOT authenticated THEN RETURN false; END IF;
    END IF;
    IF person.is_active IS NOT TRUE THEN RETURN false; END IF;
    INSERT INTO public.audit_logs(actor_user_id,entity_type,action,new_values)
        VALUES(person.user_id,'local_staff',operation,jsonb_build_object('actor',person.username,'target',detail));
    RETURN true;
END $$;
REVOKE ALL ON FUNCTION local_demo.staff_change(uuid,text,uuid,uuid,text,text,boolean,text),
 local_demo.staff_event(uuid,text,text,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION local_demo.staff_change(uuid,text,uuid,uuid,text,text,boolean,text),
 local_demo.staff_event(uuid,text,text,boolean) TO ge_local_demo;
GRANT SELECT ON local_demo.staff_directory, local_demo.staff_activity TO ge_local_demo;
GRANT SELECT(is_owner) ON local_demo.staff_keys TO ge_local_demo;
COMMIT;
