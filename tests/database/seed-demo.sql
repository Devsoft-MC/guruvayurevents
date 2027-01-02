-- Run only via seed-demo.py, inside its guarded transaction.
DO $seed$
DECLARE
    data jsonb := (SELECT payload FROM fixture);
    obj record;
    populated boolean;
    rowdata jsonb;
    category text;
    service_key text;
    service_pk bigint;
    vendor_pk bigint;
    property_pk bigint;
    room_pk bigint;
    guest_pk bigint;
    customer_pk bigint;
    booking_pk bigint;
    item_pk bigint;
    amount numeric;
    ref text;
BEGIN
    IF current_database() <> 'guruvayurevents_dev' OR
       (SELECT count(*) FROM pg_tables WHERE schemaname='public') <> 120 THEN
        RAISE EXCEPTION 'Expected reviewed development schema';
    END IF;
    FOR obj IN SELECT tablename FROM pg_tables WHERE schemaname='public' ORDER BY tablename LOOP
        EXECUTE format('LOCK TABLE public.%I IN SHARE ROW EXCLUSIVE MODE',obj.tablename);
        EXECUTE format('SELECT EXISTS (SELECT FROM public.%I)',obj.tablename) INTO populated;
        IF populated THEN RAISE EXCEPTION 'Development database already populated'; END IF;
    END LOOP;

    CREATE TEMP TABLE service_map(code text PRIMARY KEY, label text UNIQUE, pk bigint) ON COMMIT DROP;
    INSERT INTO service_map(code,label) VALUES
        ('stay','Accommodation'),('halls','Wedding halls'),('makeup','Bridal makeup'),
        ('photography','Photography'),('catering','Catering'),('flowers','Flowers'),('tours','Tours');
    FOR category IN SELECT label FROM service_map LOOP
        INSERT INTO services(service_name) VALUES(category) RETURNING id INTO service_pk;
        UPDATE service_map SET pk=service_pk WHERE label=category;
    END LOOP;
    CREATE TEMP TABLE vendor_map(src bigint PRIMARY KEY, pk bigint) ON COMMIT DROP;
    FOR rowdata IN SELECT jsonb_array_elements(data->'Vendors') LOOP
        SELECT pk INTO STRICT service_pk FROM service_map WHERE label=rowdata->>'Service';
        INSERT INTO vendors(vendor_name,registration_status,is_active)
        VALUES(rowdata->>'Name',CASE WHEN (rowdata->>'Approved')::boolean THEN 'Approved' ELSE 'Pending' END,
               (rowdata->>'Approved')::boolean AND NOT (rowdata->>'Paused')::boolean)
        RETURNING id INTO vendor_pk;
        INSERT INTO vendor_map VALUES((rowdata->>'Id')::bigint,vendor_pk);
        INSERT INTO vendor_service_offerings(vendor_id,service_id,is_active)
        SELECT id,service_pk,is_active FROM vendors WHERE id=vendor_pk;
    END LOOP;

    CREATE TEMP TABLE room_map(src bigint PRIMARY KEY, pk bigint, prop bigint, vendor bigint) ON COMMIT DROP;
    FOR rowdata IN SELECT jsonb_array_elements(data->'Rooms') LOOP
        SELECT pk INTO STRICT vendor_pk FROM vendor_map WHERE src=(rowdata->>'VendorId')::bigint;
        SELECT property_id INTO property_pk FROM accommodation_property
            WHERE vendor_id=vendor_pk AND property_name=rowdata->>'Property';
        IF NOT FOUND THEN
            INSERT INTO accommodation_property(property_name,vendor_id) VALUES(rowdata->>'Property',vendor_pk)
            RETURNING property_id INTO property_pk;
        END IF;
        INSERT INTO accommodation_room_type(property_id,room_type_name,total_rooms,base_price)
        VALUES(property_pk,rowdata->>'Type',(rowdata->>'Quantity')::int,(rowdata->>'Rate')::numeric)
        RETURNING room_type_id INTO room_pk;
        INSERT INTO room_map VALUES((rowdata->>'Id')::bigint,room_pk,property_pk,vendor_pk);
    END LOOP;

    -- Each fixture entry is standalone. Keep the original group and paid flags in item details.
    FOR rowdata IN SELECT jsonb_array_elements((data->'Stays') || (data->'Requests')) LOOP
        service_key := coalesce(rowdata->>'Service','stay');
        SELECT pk INTO STRICT service_pk FROM service_map WHERE code=service_key;
        ref := 'DEMO-' || service_key || '-' || (rowdata->>'Id');
        amount := (rowdata->>'Total')::numeric;
        INSERT INTO customers(full_name) VALUES(coalesce(rowdata->>'Guest',rowdata->>'Customer'))
        RETURNING id INTO customer_pk;
        INSERT INTO bookings(booking_reference,customer_id,status,total_amount,currency_code)
        VALUES(ref,customer_pk,rowdata->>'Status',amount,'INR') RETURNING id INTO booking_pk;
        INSERT INTO booking_items(booking_id,service_id,item_type,quantity,unit_price,line_total,details)
        VALUES(booking_pk,service_pk,service_key,1,amount,amount,rowdata) RETURNING id INTO item_pk;
        vendor_pk := NULL;
        IF service_key='stay' THEN
            SELECT pk,prop,vendor INTO STRICT room_pk,property_pk,vendor_pk FROM room_map
            WHERE src=(rowdata->>'RoomId')::bigint;
            INSERT INTO accommodation_guest(guest_name,mobile_number,customer_id)
            VALUES(rowdata->>'Guest','DEMO-' || (rowdata->>'Id'),customer_pk) RETURNING guest_id INTO guest_pk;
            INSERT INTO accommodation_booking(booking_reference,guest_id,property_id,room_type_id,
                check_in_date,check_out_date,number_of_adults,number_of_children,booking_status,
                booking_source,booking_item_id,agreed_total,currency)
            VALUES(rowdata->>'Reference',guest_pk,property_pk,room_pk,(rowdata->>'Arrival')::date,
                (rowdata->>'Departure')::date,(rowdata->>'Adults')::int,(rowdata->>'Children')::int,
                rowdata->>'Status','Demo',item_pk,amount,'INR');
        ELSE
            INSERT INTO booking_requests(booking_id,customer_id,request_text,status)
            VALUES(booking_pk,customer_pk,rowdata->>'Details',rowdata->>'Status');
            IF rowdata->>'VendorId' IS NOT NULL THEN
                SELECT pk INTO STRICT vendor_pk FROM vendor_map WHERE src=(rowdata->>'VendorId')::bigint;
            END IF;
        END IF;
        IF vendor_pk IS NOT NULL THEN
            INSERT INTO booking_assignments(booking_id,vendor_id,status)
            VALUES(booking_pk,vendor_pk,rowdata->>'Status');
        END IF;
        IF (rowdata->>'Paid')::boolean THEN
            INSERT INTO payment_records(customer_id,booking_id,amount,currency_code,status,external_reference)
            VALUES(customer_pk,booking_pk,amount,'INR','Paid',ref);
        END IF;
    END LOOP;
    IF (SELECT count(*) FROM vendors) <> 20 OR (SELECT count(*) FROM accommodation_room_type) <> 20
       OR (SELECT count(*) FROM accommodation_booking) <> 21 OR (SELECT count(*) FROM booking_requests) <> 120
       OR (SELECT count(*) FROM booking_items) <> 141 OR (SELECT count(*) FROM payment_records) <> 35 THEN
        RAISE EXCEPTION 'Fixture totals differ';
    END IF;
END $seed$;
COMMIT;
