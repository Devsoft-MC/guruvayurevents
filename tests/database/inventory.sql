select count(*) from pg_tables where schemaname='public';
INSERT INTO accommodation_property(property_name) VALUES ('Fixture');
INSERT INTO accommodation_room_type(property_id,room_type_name) VALUES (1,'Fixture');
INSERT INTO accommodation_room_availability(property_id,room_type_id,availability_date,total_rooms,available_rooms) VALUES (1,1,'2030-01-01',2,2),(1,1,'2030-01-02',2,2);
DO $$
BEGIN
 BEGIN
  PERFORM reserve_accommodation_rooms(1,'2030-01-01','2030-01-04',1);
  RAISE EXCEPTION 'missing date accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM NOT LIKE 'Insufficient availability%' THEN RAISE; END IF;
 END;
 IF EXISTS(SELECT FROM accommodation_room_availability WHERE available_rooms<>2) THEN RAISE EXCEPTION 'partial change'; END IF;
 PERFORM reserve_accommodation_rooms(1,'2030-01-01','2030-01-03',1);
 PERFORM reserve_accommodation_rooms(1,'2030-01-01','2030-01-03',1);
 PERFORM release_accommodation_rooms(1,'2030-01-01','2030-01-03',1);
 PERFORM release_accommodation_rooms(1,'2030-01-01','2030-01-03',1);
 IF EXISTS(SELECT FROM accommodation_room_availability WHERE available_rooms<>2) THEN RAISE EXCEPTION 'unexpected inventory'; END IF;
END $$;
