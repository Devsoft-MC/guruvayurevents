# PostgreSQL data dictionary

Captured 2026-12-30T05:48:05.31312+00:00 from `public`. All 120 tables were empty. Identity modes are ALWAYS and BY DEFAULT. See [schema.sql](schema.sql) for sequence definitions and functions.

## accommodation_amenity

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`amenity_id` | `bigint` | No | ALWAYS | —
`amenity_name` | `character varying(150)` | No | — | —
`amenity_category` | `character varying(100)` | Yes | — | —
`description` | `text` | Yes | — | —
`icon_name` | `character varying(100)` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp without time zone` | Yes | — | —

### Constraints and indexes for accommodation_amenity

- `accommodation_amenity_amenity_name_key` `UNIQUE (amenity_name)`
- `accommodation_amenity_pkey` `PRIMARY KEY (amenity_id)`
- `CREATE UNIQUE INDEX accommodation_amenity_pkey ON public.accommodation_amenity USING btree (amenity_id)`
- `CREATE UNIQUE INDEX accommodation_amenity_amenity_name_key ON public.accommodation_amenity USING btree (amenity_name)`

## accommodation_availability_verification

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`verification_id` | `bigint` | No | BY DEFAULT | —
`property_id` | `bigint` | No | — | —
`room_type_id` | `bigint` | Yes | — | —
`unit_id` | `bigint` | Yes | — | —
`verification_date` | `timestamp with time zone` | Yes | — | `CURRENT_TIMESTAMP`
`verification_status` | `character varying(50)` | Yes | — | `'Needs Verification'::character varying`
`verified_by` | `character varying(150)` | Yes | — | —
`verification_method` | `character varying(50)` | Yes | — | —
`next_verification_due_at` | `timestamp with time zone` | Yes | — | —
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | Yes | — | `CURRENT_TIMESTAMP`

### Constraints and indexes for accommodation_availability_verification

- `accommodation_availability_verification_pkey` `PRIMARY KEY (verification_id)`
- `fk_verification_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `fk_verification_room_type` `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
- `fk_verification_unit` `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
- `CREATE UNIQUE INDEX accommodation_availability_verification_pkey ON public.accommodation_availability_verification USING btree (verification_id)`

## accommodation_booking

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`booking_id` | `bigint` | No | ALWAYS | —
`booking_reference` | `character varying(50)` | Yes | — | —
`guest_id` | `bigint` | No | — | —
`property_id` | `bigint` | No | — | —
`unit_id` | `bigint` | Yes | — | —
`check_in_date` | `date` | No | — | —
`check_out_date` | `date` | No | — | —
`number_of_adults` | `integer` | Yes | — | `1`
`number_of_children` | `integer` | Yes | — | `0`
`booking_status` | `character varying(30)` | Yes | — | `'Pending'::character varying`
`booking_source` | `character varying(50)` | Yes | — | —
`special_requests` | `text` | Yes | — | —
`admin_remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp without time zone` | Yes | — | —
`booking_item_id` | `bigint` | Yes | — | —
`room_type_id` | `bigint` | Yes | — | —
`agreed_total` | `numeric(18,2)` | Yes | — | —
`currency` | `character varying(3)` | Yes | — | `'INR'::character varying`
`pricing_snapshot` | `jsonb` | Yes | — | —
`cancellation_policy_snapshot` | `jsonb` | Yes | — | —

### Constraints and indexes for accommodation_booking

- `accommodation_booking_booking_reference_key` `UNIQUE (booking_reference)`
- `accommodation_booking_pkey` `PRIMARY KEY (booking_id)`
- `chk_accommodation_agreed_total` `CHECK ((agreed_total >= (0)::numeric))`
- `chk_accommodation_booking_dates` `CHECK ((check_out_date > check_in_date))`
- `chk_accommodation_dates_final` `CHECK ((check_out_date > check_in_date))`
- `fk_accommodation_booking_booking_item_id` `FOREIGN KEY (booking_item_id) REFERENCES booking_items(id)`
- `fk_accommodation_booking_room_type_id` `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
- `fk_booking_guest` `FOREIGN KEY (guest_id) REFERENCES accommodation_guest(guest_id)`
- `fk_booking_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `fk_booking_property_unit` `FOREIGN KEY (property_id, unit_id) REFERENCES accommodation_unit(property_id, unit_id)`
- `CREATE UNIQUE INDEX accommodation_booking_pkey ON public.accommodation_booking USING btree (booking_id)`
- `CREATE UNIQUE INDEX accommodation_booking_booking_reference_key ON public.accommodation_booking USING btree (booking_reference)`
- `CREATE INDEX idx_accommodation_booking_item ON public.accommodation_booking USING btree (booking_item_id)`
- `CREATE UNIQUE INDEX uq_accommodation_booking_item ON public.accommodation_booking USING btree (booking_item_id) WHERE (booking_item_id IS NOT NULL)`
- `CREATE INDEX idx_accommodation_booking_guest ON public.accommodation_booking USING btree (guest_id)`
- `CREATE INDEX idx_accommodation_booking_property ON public.accommodation_booking USING btree (property_id)`
- `CREATE INDEX idx_accommodation_booking_dates ON public.accommodation_booking USING btree (check_in_date, check_out_date)`

## accommodation_booking_allocation

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`allocation_id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | No | — | —
`room_type_id` | `bigint` | Yes | — | —
`unit_id` | `bigint` | Yes | — | —
`allocated_quantity` | `integer` | Yes | — | `1`
`allocation_start` | `date` | No | — | —
`allocation_end` | `date` | No | — | —
`allocation_status` | `character varying(50)` | Yes | — | `'Held'::character varying`
`allocated_by` | `character varying(150)` | Yes | — | —
`allocated_at` | `timestamp with time zone` | Yes | — | `CURRENT_TIMESTAMP`
`remarks` | `text` | Yes | — | —

### Constraints and indexes for accommodation_booking_allocation

- `accommodation_booking_allocation_pkey` `PRIMARY KEY (allocation_id)`
- `chk_allocation_dates` `CHECK ((allocation_end > allocation_start))`
- `chk_allocation_quantity` `CHECK ((allocated_quantity > 0))`
- `chk_allocation_resource` `CHECK ((((room_type_id IS NOT NULL) AND (unit_id IS NULL)) OR ((room_type_id IS NULL) AND (unit_id IS NOT NULL))))`
- `chk_allocation_status` `CHECK (((allocation_status)::text = ANY ((ARRAY['Held'::character varying, 'Confirmed'::character varying, 'Released'::character varying, 'Cancelled'::character varying])::text[])))`
- `chk_allocation_unit_quantity` `CHECK (((unit_id IS NULL) OR (allocated_quantity = 1)))`
- `ex_accommodation_unit_no_overlap` `EXCLUDE USING gist (unit_id WITH =, daterange(allocation_start, allocation_end, '[)'::text) WITH &&) WHERE (((unit_id IS NOT NULL) AND ((allocation_status)::text = ANY ((ARRAY['Held'::character varying, 'Confirmed'::character varying])::text[]))))`
- `fk_allocation_booking` `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
- `fk_allocation_room_type` `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
- `fk_allocation_unit` `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
- `CREATE UNIQUE INDEX accommodation_booking_allocation_pkey ON public.accommodation_booking_allocation USING btree (allocation_id)`
- `CREATE INDEX ex_accommodation_unit_no_overlap ON public.accommodation_booking_allocation USING gist (unit_id, daterange(allocation_start, allocation_end, '[)'::text)) WHERE ((unit_id IS NOT NULL) AND ((allocation_status)::text = ANY ((ARRAY['Held'::character varying, 'Confirmed'::character varying])::text[])))`

## accommodation_booking_coordination

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`coordination_id` | `bigint` | No | ALWAYS | —
`booking_id` | `bigint` | No | — | —
`coordination_date` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`contact_type` | `character varying(30)` | Yes | — | —
`contacted_person` | `character varying(150)` | Yes | — | —
`contact_number` | `character varying(20)` | Yes | — | —
`communication_method` | `character varying(30)` | Yes | — | `'Phone'::character varying`
`coordination_status` | `character varying(50)` | Yes | — | —
`discussion_summary` | `text` | Yes | — | —
`next_followup_date` | `timestamp without time zone` | Yes | — | —
`assigned_staff` | `character varying(150)` | Yes | — | —
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`

### Constraints and indexes for accommodation_booking_coordination

- `accommodation_booking_coordination_pkey` `PRIMARY KEY (coordination_id)`
- `fk_booking_coordination_booking` `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
- `CREATE UNIQUE INDEX accommodation_booking_coordination_pkey ON public.accommodation_booking_coordination USING btree (coordination_id)`

## accommodation_booking_fee

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`fee_id` | `bigint` | No | ALWAYS | —
`booking_id` | `bigint` | No | — | —
`fee_type` | `character varying(30)` | No | — | —
`calculation_type` | `character varying(20)` | No | — | —
`calculation_value` | `numeric(12,2)` | No | — | —
`calculated_amount` | `numeric(12,2)` | No | — | —
`currency` | `character varying(10)` | Yes | — | `'INR'::character varying`
`fee_status` | `character varying(30)` | Yes | — | `'Pending'::character varying`
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`

### Constraints and indexes for accommodation_booking_fee

- `accommodation_booking_fee_pkey` `PRIMARY KEY (fee_id)`
- `fk_booking_fee_booking` `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
- `CREATE UNIQUE INDEX accommodation_booking_fee_pkey ON public.accommodation_booking_fee USING btree (fee_id)`

## accommodation_booking_payment

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`payment_id` | `bigint` | No | ALWAYS | —
`booking_id` | `bigint` | No | — | —
`payment_type` | `character varying(30)` | Yes | — | —
`payment_date` | `timestamp without time zone` | Yes | — | —
`amount` | `numeric(12,2)` | No | — | —
`currency` | `character varying(10)` | Yes | — | `'INR'::character varying`
`payment_method` | `character varying(50)` | Yes | — | —
`payment_status` | `character varying(30)` | Yes | — | `'Pending'::character varying`
`transaction_reference` | `character varying(150)` | Yes | — | —
`received_by` | `character varying(150)` | Yes | — | —
`verified_by` | `character varying(150)` | Yes | — | —
`verified_at` | `timestamp without time zone` | Yes | — | —
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`central_payment_id` | `bigint` | Yes | — | —

### Constraints and indexes for accommodation_booking_payment

- `accommodation_booking_payment_pkey` `PRIMARY KEY (payment_id)`
- `fk_accommodation_booking_payment_central_payment_id` `FOREIGN KEY (central_payment_id) REFERENCES payment_records(id)`
- `fk_booking_payment_booking` `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
- `CREATE UNIQUE INDEX accommodation_booking_payment_pkey ON public.accommodation_booking_payment USING btree (payment_id)`
- `CREATE INDEX idx_accommodation_payment_central ON public.accommodation_booking_payment USING btree (central_payment_id)`
- `CREATE UNIQUE INDEX uq_accommodation_central_payment ON public.accommodation_booking_payment USING btree (central_payment_id) WHERE (central_payment_id IS NOT NULL)`

## accommodation_booking_request

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`request_id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`customer_id` | `bigint` | Yes | — | —
`property_id` | `bigint` | No | — | —
`room_type_id` | `bigint` | Yes | — | —
`unit_id` | `bigint` | Yes | — | —
`requested_check_in` | `date` | No | — | —
`requested_check_out` | `date` | No | — | —
`requested_rooms` | `integer` | Yes | — | `1`
`number_of_adults` | `integer` | Yes | — | `1`
`number_of_children` | `integer` | Yes | — | `0`
`customer_name` | `character varying(150)` | No | — | —
`customer_mobile` | `character varying(30)` | No | — | —
`customer_email` | `character varying(200)` | Yes | — | —
`request_status` | `character varying(50)` | Yes | — | `'Submitted'::character varying`
`special_requests` | `text` | Yes | — | —
`staff_remarks` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for accommodation_booking_request

- `accommodation_booking_request_pkey` `PRIMARY KEY (request_id)`
- `chk_accommodation_request_dates` `CHECK ((requested_check_out > requested_check_in))`
- `fk_accommodation_booking_request_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `fk_request_booking` `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
- `fk_request_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `fk_request_room_type` `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
- `fk_request_unit` `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
- `CREATE UNIQUE INDEX accommodation_booking_request_pkey ON public.accommodation_booking_request USING btree (request_id)`

## accommodation_booking_status_history

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`history_id` | `bigint` | No | ALWAYS | —
`booking_id` | `bigint` | No | — | —
`previous_status` | `character varying(30)` | Yes | — | —
`new_status` | `character varying(30)` | No | — | —
`changed_by` | `character varying(150)` | Yes | — | —
`change_reason` | `text` | Yes | — | —
`changed_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`remarks` | `text` | Yes | — | —

### Constraints and indexes for accommodation_booking_status_history

- `accommodation_booking_status_history_pkey` `PRIMARY KEY (history_id)`
- `fk_booking_status_history_booking` `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
- `CREATE UNIQUE INDEX accommodation_booking_status_history_pkey ON public.accommodation_booking_status_history USING btree (history_id)`

## accommodation_cancellation_policy

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`policy_id` | `bigint` | No | ALWAYS | —
`property_id` | `bigint` | No | — | —
`policy_name` | `character varying(150)` | No | — | —
`description` | `text` | Yes | — | —
`cancellation_deadline_hours` | `integer` | Yes | — | —
`refund_percentage` | `numeric(5,2)` | Yes | — | —
`penalty_amount` | `numeric(12,2)` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp without time zone` | Yes | — | —

### Constraints and indexes for accommodation_cancellation_policy

- `accommodation_cancellation_policy_pkey` `PRIMARY KEY (policy_id)`
- `fk_cancellation_policy_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `CREATE UNIQUE INDEX accommodation_cancellation_policy_pkey ON public.accommodation_cancellation_policy USING btree (policy_id)`

## accommodation_cancellation_policy_assignment

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`assignment_id` | `bigint` | No | ALWAYS | —
`policy_id` | `bigint` | No | — | —
`property_id` | `bigint` | No | — | —
`room_type_id` | `bigint` | Yes | — | —
`pricing_id` | `bigint` | Yes | — | —
`effective_from` | `date` | Yes | — | —
`effective_to` | `date` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`

### Constraints and indexes for accommodation_cancellation_policy_assignment

- `accommodation_cancellation_policy_assignment_pkey` `PRIMARY KEY (assignment_id)`
- `fk_policy_assignment_policy` `FOREIGN KEY (policy_id) REFERENCES accommodation_cancellation_policy(policy_id)`
- `fk_policy_assignment_pricing` `FOREIGN KEY (pricing_id) REFERENCES accommodation_pricing(pricing_id)`
- `fk_policy_assignment_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `fk_policy_assignment_room_type` `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
- `CREATE UNIQUE INDEX accommodation_cancellation_policy_assignment_pkey ON public.accommodation_cancellation_policy_assignment USING btree (assignment_id)`

## accommodation_guest

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`guest_id` | `bigint` | No | ALWAYS | —
`guest_name` | `character varying(200)` | No | — | —
`mobile_number` | `character varying(20)` | No | — | —
`alternate_mobile` | `character varying(20)` | Yes | — | —
`email` | `character varying(200)` | Yes | — | —
`address` | `text` | Yes | — | —
`city` | `character varying(100)` | Yes | — | —
`state` | `character varying(100)` | Yes | — | —
`country` | `character varying(100)` | Yes | — | `'India'::character varying`
`id_proof_type` | `character varying(50)` | Yes | — | —
`id_proof_number` | `character varying(100)` | Yes | — | —
`remarks` | `text` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp without time zone` | Yes | — | —
`customer_id` | `bigint` | Yes | — | —

### Constraints and indexes for accommodation_guest

- `accommodation_guest_pkey` `PRIMARY KEY (guest_id)`
- `fk_accommodation_guest_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `CREATE UNIQUE INDEX accommodation_guest_pkey ON public.accommodation_guest USING btree (guest_id)`
- `CREATE INDEX idx_accommodation_guest_customer ON public.accommodation_guest USING btree (customer_id)`

## accommodation_pricing

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`pricing_id` | `bigint` | No | ALWAYS | —
`property_id` | `bigint` | No | — | —
`room_type_id` | `bigint` | No | — | —
`price_name` | `character varying(150)` | Yes | — | —
`price_type` | `character varying(30)` | Yes | — | `'Standard'::character varying`
`start_date` | `date` | Yes | — | —
`end_date` | `date` | Yes | — | —
`day_of_week` | `integer` | Yes | — | —
`base_price` | `numeric(12,2)` | No | — | —
`extra_adult_price` | `numeric(12,2)` | Yes | — | `0`
`extra_child_price` | `numeric(12,2)` | Yes | — | `0`
`currency` | `character varying(10)` | Yes | — | `'INR'::character varying`
`minimum_nights` | `integer` | Yes | — | `1`
`is_active` | `boolean` | Yes | — | `true`
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp without time zone` | Yes | — | —
`unit_id` | `bigint` | Yes | — | —
`priority` | `integer` | Yes | — | `0`

### Constraints and indexes for accommodation_pricing

- `accommodation_pricing_pkey` `PRIMARY KEY (pricing_id)`
- `accommodation_pricing_property_id_fkey` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `accommodation_pricing_room_type_id_fkey` `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
- `chk_accommodation_pricing_amount` `CHECK ((base_price >= (0)::numeric))`
- `fk_accommodation_pricing_unit_id` `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
- `CREATE UNIQUE INDEX accommodation_pricing_pkey ON public.accommodation_pricing USING btree (pricing_id)`
- `CREATE INDEX idx_accommodation_pricing_unit ON public.accommodation_pricing USING btree (unit_id)`

## accommodation_property

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`property_id` | `bigint` | No | ALWAYS | —
`property_name` | `character varying(200)` | No | — | —
`property_type` | `character varying(50)` | Yes | — | —
`address` | `text` | Yes | — | —
`locality` | `character varying(150)` | Yes | — | —
`city` | `character varying(100)` | Yes | — | —
`district` | `character varying(100)` | Yes | — | —
`state` | `character varying(100)` | Yes | — | `'Kerala'::character varying`
`pincode` | `character varying(10)` | Yes | — | —
`contact_name` | `character varying(150)` | Yes | — | —
`contact_mobile` | `character varying(20)` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp without time zone` | Yes | — | —
`vendor_id` | `bigint` | Yes | — | —

### Constraints and indexes for accommodation_property

- `accommodation_property_pkey` `PRIMARY KEY (property_id)`
- `fk_accommodation_property_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `CREATE UNIQUE INDEX accommodation_property_pkey ON public.accommodation_property USING btree (property_id)`
- `CREATE INDEX idx_accommodation_property_vendor ON public.accommodation_property USING btree (vendor_id)`

## accommodation_property_amenity

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`property_amenity_id` | `bigint` | No | ALWAYS | —
`property_id` | `bigint` | No | — | —
`amenity_id` | `bigint` | No | — | —
`is_available` | `boolean` | Yes | — | `true`
`is_chargeable` | `boolean` | Yes | — | `false`
`additional_charge` | `numeric(12,2)` | Yes | — | `0`
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`

### Constraints and indexes for accommodation_property_amenity

- `accommodation_property_amenity_pkey` `PRIMARY KEY (property_amenity_id)`
- `accommodation_property_amenity_property_id_amenity_id_key` `UNIQUE (property_id, amenity_id)`
- `fk_property_amenity_amenity` `FOREIGN KEY (amenity_id) REFERENCES accommodation_amenity(amenity_id)`
- `fk_property_amenity_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `CREATE UNIQUE INDEX accommodation_property_amenity_pkey ON public.accommodation_property_amenity USING btree (property_amenity_id)`
- `CREATE UNIQUE INDEX accommodation_property_amenity_property_id_amenity_id_key ON public.accommodation_property_amenity USING btree (property_id, amenity_id)`

## accommodation_property_image

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`image_id` | `bigint` | No | ALWAYS | —
`property_id` | `bigint` | No | — | —
`image_url` | `text` | No | — | —
`image_title` | `character varying(200)` | Yes | — | —
`image_description` | `text` | Yes | — | —
`is_cover_image` | `boolean` | Yes | — | `false`
`display_order` | `integer` | Yes | — | `0`
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp without time zone` | Yes | — | —

### Constraints and indexes for accommodation_property_image

- `accommodation_property_image_pkey` `PRIMARY KEY (image_id)`
- `fk_property_image_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `CREATE UNIQUE INDEX accommodation_property_image_pkey ON public.accommodation_property_image USING btree (image_id)`

## accommodation_provider_contact

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`contact_id` | `bigint` | No | BY DEFAULT | —
`property_id` | `bigint` | No | — | —
`contact_name` | `character varying(150)` | No | — | —
`designation` | `character varying(100)` | Yes | — | —
`mobile_number` | `character varying(30)` | Yes | — | —
`alternate_mobile` | `character varying(30)` | Yes | — | —
`email` | `character varying(200)` | Yes | — | —
`preferred_contact_method` | `character varying(50)` | Yes | — | —
`is_primary` | `boolean` | Yes | — | `false`
`is_active` | `boolean` | Yes | — | `true`
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for accommodation_provider_contact

- `accommodation_provider_contact_pkey` `PRIMARY KEY (contact_id)`
- `fk_provider_contact_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `CREATE UNIQUE INDEX accommodation_provider_contact_pkey ON public.accommodation_provider_contact USING btree (contact_id)`

## accommodation_room_amenity

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`room_amenity_id` | `bigint` | No | ALWAYS | —
`room_type_id` | `bigint` | Yes | — | —
`unit_id` | `bigint` | Yes | — | —
`amenity_id` | `bigint` | No | — | —
`is_available` | `boolean` | Yes | — | `true`
`is_chargeable` | `boolean` | Yes | — | `false`
`additional_charge` | `numeric(12,2)` | Yes | — | `0`
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`

### Constraints and indexes for accommodation_room_amenity

- `accommodation_room_amenity_pkey` `PRIMARY KEY (room_amenity_id)`
- `fk_room_amenity_amenity` `FOREIGN KEY (amenity_id) REFERENCES accommodation_amenity(amenity_id)`
- `fk_room_amenity_room_type` `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
- `fk_room_amenity_unit` `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
- `CREATE UNIQUE INDEX accommodation_room_amenity_pkey ON public.accommodation_room_amenity USING btree (room_amenity_id)`

## accommodation_room_availability

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`availability_id` | `bigint` | No | ALWAYS | —
`property_id` | `bigint` | No | — | —
`room_type_id` | `bigint` | No | — | —
`availability_date` | `date` | No | — | —
`total_rooms` | `integer` | No | — | `0`
`available_rooms` | `integer` | No | — | `0`
`blocked_rooms` | `integer` | No | — | `0`
`is_available` | `boolean` | Yes | — | `true`
`last_verified_at` | `timestamp without time zone` | Yes | — | —
`verified_by` | `character varying(150)` | Yes | — | —
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp without time zone` | Yes | — | —

### Constraints and indexes for accommodation_room_availability

- `accommodation_room_availability_pkey` `PRIMARY KEY (availability_id)`
- `chk_accommodation_inventory` `CHECK (((available_rooms >= 0) AND (blocked_rooms >= 0) AND (total_rooms >= 0) AND ((available_rooms + blocked_rooms) <= total_rooms)))`
- `chk_availability_available_rooms` `CHECK ((available_rooms >= 0))`
- `chk_availability_blocked_rooms` `CHECK ((blocked_rooms >= 0))`
- `chk_availability_room_balance` `CHECK (((available_rooms + blocked_rooms) <= total_rooms))`
- `chk_availability_total_rooms` `CHECK ((total_rooms >= 0))`
- `chk_available_rooms` `CHECK ((available_rooms >= 0))`
- `chk_total_rooms` `CHECK ((total_rooms >= 0))`
- `fk_availability_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `fk_availability_room_type` `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
- `uq_room_availability` `UNIQUE (room_type_id, availability_date)`
- `CREATE UNIQUE INDEX accommodation_room_availability_pkey ON public.accommodation_room_availability USING btree (availability_id)`
- `CREATE UNIQUE INDEX uq_room_availability ON public.accommodation_room_availability USING btree (room_type_id, availability_date)`
- `CREATE INDEX idx_accommodation_availability_date ON public.accommodation_room_availability USING btree (availability_date)`

## accommodation_room_image

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`image_id` | `bigint` | No | ALWAYS | —
`room_type_id` | `bigint` | Yes | — | —
`unit_id` | `bigint` | Yes | — | —
`image_url` | `text` | No | — | —
`image_title` | `character varying(200)` | Yes | — | —
`image_description` | `text` | Yes | — | —
`is_primary` | `boolean` | Yes | — | `false`
`display_order` | `integer` | Yes | — | `0`
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp without time zone` | Yes | — | —

### Constraints and indexes for accommodation_room_image

- `accommodation_room_image_pkey` `PRIMARY KEY (image_id)`
- `chk_room_image_owner` `CHECK ((((room_type_id IS NOT NULL) AND (unit_id IS NULL)) OR ((room_type_id IS NULL) AND (unit_id IS NOT NULL))))`
- `fk_room_image_room_type` `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
- `fk_room_image_unit` `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
- `CREATE UNIQUE INDEX accommodation_room_image_pkey ON public.accommodation_room_image USING btree (image_id)`

## accommodation_room_type

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`room_type_id` | `bigint` | No | ALWAYS | —
`property_id` | `bigint` | No | — | —
`room_type_name` | `character varying(150)` | No | — | —
`description` | `text` | Yes | — | —
`total_rooms` | `integer` | Yes | — | `0`
`max_adults` | `integer` | Yes | — | `2`
`max_children` | `integer` | Yes | — | `0`
`max_occupancy` | `integer` | Yes | — | —
`bed_type` | `character varying(100)` | Yes | — | —
`room_size_sqft` | `numeric(10,2)` | Yes | — | —
`has_ac` | `boolean` | Yes | — | `false`
`base_price` | `numeric(12,2)` | Yes | — | —
`extra_adult_price` | `numeric(12,2)` | Yes | — | —
`extra_child_price` | `numeric(12,2)` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp without time zone` | Yes | — | —

### Constraints and indexes for accommodation_room_type

- `accommodation_room_type_pkey` `PRIMARY KEY (room_type_id)`
- `fk_room_type_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `uq_room_type_property_pair` `UNIQUE (property_id, room_type_id)`
- `CREATE UNIQUE INDEX accommodation_room_type_pkey ON public.accommodation_room_type USING btree (room_type_id)`
- `CREATE UNIQUE INDEX uq_room_type_property_pair ON public.accommodation_room_type USING btree (property_id, room_type_id)`

## accommodation_unit

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`unit_id` | `bigint` | No | ALWAYS | —
`property_id` | `bigint` | No | — | —
`unit_name` | `character varying(150)` | No | — | —
`unit_type` | `character varying(50)` | Yes | — | —
`unit_number` | `character varying(50)` | Yes | — | —
`floor_number` | `character varying(20)` | Yes | — | —
`max_adults` | `integer` | Yes | — | `2`
`max_children` | `integer` | Yes | — | `0`
`max_occupancy` | `integer` | Yes | — | —
`number_of_bedrooms` | `integer` | Yes | — | `1`
`number_of_bathrooms` | `integer` | Yes | — | `1`
`has_ac` | `boolean` | Yes | — | `false`
`is_active` | `boolean` | Yes | — | `true`
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp without time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp without time zone` | Yes | — | —
`room_type_id` | `bigint` | Yes | — | —

### Constraints and indexes for accommodation_unit

- `accommodation_unit_pkey` `PRIMARY KEY (unit_id)`
- `fk_accommodation_unit_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `fk_unit_property_room_type` `FOREIGN KEY (property_id, room_type_id) REFERENCES accommodation_room_type(property_id, room_type_id)`
- `uq_unit_property_pair` `UNIQUE (property_id, unit_id)`
- `CREATE UNIQUE INDEX accommodation_unit_pkey ON public.accommodation_unit USING btree (unit_id)`
- `CREATE UNIQUE INDEX uq_unit_property_pair ON public.accommodation_unit USING btree (property_id, unit_id)`

## accommodation_unit_availability

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`unit_availability_id` | `bigint` | No | BY DEFAULT | —
`property_id` | `bigint` | No | — | —
`unit_id` | `bigint` | No | — | —
`availability_date` | `date` | No | — | —
`availability_status` | `character varying(50)` | Yes | — | `'Available'::character varying`
`last_verified_at` | `timestamp with time zone` | Yes | — | —
`verified_by` | `character varying(150)` | Yes | — | —
`remarks` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | Yes | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for accommodation_unit_availability

- `accommodation_unit_availability_pkey` `PRIMARY KEY (unit_availability_id)`
- `chk_unit_availability_status` `CHECK (((availability_status)::text = ANY ((ARRAY['Available'::character varying, 'Held'::character varying, 'Booked'::character varying, 'Blocked'::character varying, 'Unavailable'::character varying])::text[])))`
- `fk_unit_availability_property` `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
- `fk_unit_availability_unit` `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
- `CREATE UNIQUE INDEX accommodation_unit_availability_pkey ON public.accommodation_unit_availability USING btree (unit_availability_id)`
- `CREATE INDEX idx_accommodation_unit_availability_date ON public.accommodation_unit_availability USING btree (availability_date)`

## activity_logs

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`user_id` | `bigint` | Yes | — | —
`activity_type` | `character varying(100)` | Yes | — | —
`details` | `jsonb` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for activity_logs

- `activity_logs_pkey` `PRIMARY KEY (id)`
- `fk_activity_logs_user_id` `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
- `CREATE UNIQUE INDEX activity_logs_pkey ON public.activity_logs USING btree (id)`

## audit_logs

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`actor_user_id` | `bigint` | Yes | — | —
`entity_type` | `character varying(100)` | Yes | — | —
`entity_id` | `bigint` | Yes | — | —
`action` | `character varying(60)` | Yes | — | —
`old_values` | `jsonb` | Yes | — | —
`new_values` | `jsonb` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for audit_logs

- `audit_logs_pkey` `PRIMARY KEY (id)`
- `fk_audit_logs_actor_user_id` `FOREIGN KEY (actor_user_id) REFERENCES identity_users(id)`
- `CREATE UNIQUE INDEX audit_logs_pkey ON public.audit_logs USING btree (id)`

## booking_assignments

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`vendor_id` | `bigint` | Yes | — | —
`staff_user_id` | `bigint` | Yes | — | —
`status` | `character varying(40)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for booking_assignments

- `booking_assignments_pkey` `PRIMARY KEY (id)`
- `fk_booking_assignments_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_booking_assignments_staff_user_id` `FOREIGN KEY (staff_user_id) REFERENCES identity_users(id)`
- `fk_booking_assignments_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `CREATE UNIQUE INDEX booking_assignments_pkey ON public.booking_assignments USING btree (id)`

## booking_cancellations

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`reason` | `text` | Yes | — | —
`cancelled_by` | `bigint` | Yes | — | —
`cancelled_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for booking_cancellations

- `booking_cancellations_pkey` `PRIMARY KEY (id)`
- `fk_booking_cancellations_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_booking_cancellations_cancelled_by` `FOREIGN KEY (cancelled_by) REFERENCES identity_users(id)`
- `CREATE UNIQUE INDEX booking_cancellations_pkey ON public.booking_cancellations USING btree (id)`

## booking_confirmations

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`confirmed_by` | `bigint` | Yes | — | —
`confirmation_code` | `character varying(100)` | Yes | — | —
`confirmed_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for booking_confirmations

- `booking_confirmations_pkey` `PRIMARY KEY (id)`
- `fk_booking_confirmations_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_booking_confirmations_confirmed_by` `FOREIGN KEY (confirmed_by) REFERENCES identity_users(id)`
- `CREATE UNIQUE INDEX booking_confirmations_pkey ON public.booking_confirmations USING btree (id)`

## booking_items

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`service_id` | `bigint` | Yes | — | —
`event_id` | `bigint` | Yes | — | —
`item_type` | `character varying(60)` | Yes | — | —
`quantity` | `numeric(12,2)` | Yes | — | —
`unit_price` | `numeric(18,2)` | Yes | — | —
`line_total` | `numeric(18,2)` | Yes | — | —
`details` | `jsonb` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for booking_items

- `booking_items_pkey` `PRIMARY KEY (id)`
- `chk_booking_items_price` `CHECK ((unit_price >= (0)::numeric))`
- `chk_booking_items_quantity` `CHECK ((quantity > (0)::numeric))`
- `fk_booking_items_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_booking_items_event_id` `FOREIGN KEY (event_id) REFERENCES events(id)`
- `fk_booking_items_service_id` `FOREIGN KEY (service_id) REFERENCES services(id)`
- `CREATE UNIQUE INDEX booking_items_pkey ON public.booking_items USING btree (id)`
- `CREATE INDEX idx_booking_items_booking ON public.booking_items USING btree (booking_id)`
- `CREATE INDEX idx_booking_items_service ON public.booking_items USING btree (service_id)`

## booking_notes

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`note` | `text` | Yes | — | —
`author_user_id` | `bigint` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for booking_notes

- `booking_notes_pkey` `PRIMARY KEY (id)`
- `fk_booking_notes_author_user_id` `FOREIGN KEY (author_user_id) REFERENCES identity_users(id)`
- `fk_booking_notes_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `CREATE UNIQUE INDEX booking_notes_pkey ON public.booking_notes USING btree (id)`

## booking_participants

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`customer_id` | `bigint` | Yes | — | —
`participant_name` | `character varying(160)` | Yes | — | —
`participant_role` | `character varying(50)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for booking_participants

- `booking_participants_pkey` `PRIMARY KEY (id)`
- `fk_booking_participants_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_booking_participants_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `CREATE UNIQUE INDEX booking_participants_pkey ON public.booking_participants USING btree (id)`

## booking_requests

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`customer_id` | `bigint` | Yes | — | —
`request_text` | `text` | Yes | — | —
`status` | `character varying(40)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for booking_requests

- `booking_requests_pkey` `PRIMARY KEY (id)`
- `fk_booking_requests_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_booking_requests_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `CREATE UNIQUE INDEX booking_requests_pkey ON public.booking_requests USING btree (id)`

## booking_status_history

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`old_status` | `character varying(40)` | Yes | — | —
`new_status` | `character varying(40)` | Yes | — | —
`changed_by` | `bigint` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for booking_status_history

- `booking_status_history_pkey` `PRIMARY KEY (id)`
- `fk_booking_status_history_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_booking_status_history_changed_by` `FOREIGN KEY (changed_by) REFERENCES identity_users(id)`
- `CREATE UNIQUE INDEX booking_status_history_pkey ON public.booking_status_history USING btree (id)`

## bookings

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_reference` | `character varying(70)` | Yes | — | —
`customer_id` | `bigint` | Yes | — | —
`status` | `character varying(40)` | Yes | — | —
`total_amount` | `numeric(18,2)` | Yes | — | —
`currency_code` | `character varying(3)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for bookings

- `bookings_booking_reference_key` `UNIQUE (booking_reference)`
- `bookings_pkey` `PRIMARY KEY (id)`
- `chk_bookings_total_amount` `CHECK ((total_amount >= (0)::numeric))`
- `fk_bookings_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `CREATE UNIQUE INDEX bookings_pkey ON public.bookings USING btree (id)`
- `CREATE UNIQUE INDEX bookings_booking_reference_key ON public.bookings USING btree (booking_reference)`
- `CREATE UNIQUE INDEX uq_booking_reference ON public.bookings USING btree (booking_reference) WHERE (booking_reference IS NOT NULL)`
- `CREATE INDEX idx_bookings_customer ON public.bookings USING btree (customer_id)`

## communication_logs

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`customer_id` | `bigint` | Yes | — | —
`booking_id` | `bigint` | Yes | — | —
`channel` | `character varying(30)` | Yes | — | —
`direction` | `character varying(20)` | Yes | — | —
`summary` | `text` | Yes | — | —
`occurred_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for communication_logs

- `communication_logs_pkey` `PRIMARY KEY (id)`
- `fk_communication_logs_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_communication_logs_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `CREATE UNIQUE INDEX communication_logs_pkey ON public.communication_logs USING btree (id)`
- `CREATE INDEX idx_communication_logs_customer ON public.communication_logs USING btree (customer_id)`

## countries

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`iso_code` | `character varying(3)` | Yes | — | —
`country_name` | `character varying(120)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for countries

- `countries_iso_code_key` `UNIQUE (iso_code)`
- `countries_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX countries_pkey ON public.countries USING btree (id)`
- `CREATE UNIQUE INDEX countries_iso_code_key ON public.countries USING btree (iso_code)`

## currencies

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`currency_code` | `character varying(3)` | Yes | — | —
`currency_name` | `character varying(100)` | Yes | — | —
`symbol` | `character varying(10)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for currencies

- `currencies_currency_code_key` `UNIQUE (currency_code)`
- `currencies_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX currencies_pkey ON public.currencies USING btree (id)`
- `CREATE UNIQUE INDEX currencies_currency_code_key ON public.currencies USING btree (currency_code)`
- `CREATE UNIQUE INDEX uq_currency_code ON public.currencies USING btree (currency_code) WHERE (currency_code IS NOT NULL)`

## customer_addresses

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`customer_id` | `bigint` | No | — | —
`address_type` | `character varying(50)` | Yes | — | —
`address_line` | `text` | Yes | — | —
`locality` | `character varying(120)` | Yes | — | —
`city` | `character varying(120)` | Yes | — | —
`state` | `character varying(120)` | Yes | — | —
`pincode` | `character varying(12)` | Yes | — | —
`country` | `character varying(100)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for customer_addresses

- `customer_addresses_pkey` `PRIMARY KEY (id)`
- `fk_customer_addresses_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `CREATE UNIQUE INDEX customer_addresses_pkey ON public.customer_addresses USING btree (id)`

## customer_contacts

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`customer_id` | `bigint` | No | — | —
`contact_type` | `character varying(40)` | Yes | — | —
`contact_value` | `character varying(254)` | Yes | — | —
`is_primary` | `boolean` | Yes | — | `false`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for customer_contacts

- `customer_contacts_pkey` `PRIMARY KEY (id)`
- `fk_customer_contacts_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `CREATE UNIQUE INDEX customer_contacts_pkey ON public.customer_contacts USING btree (id)`

## customer_enquiries

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`customer_id` | `bigint` | Yes | — | —
`subject` | `character varying(200)` | Yes | — | —
`enquiry_text` | `text` | Yes | — | —
`status` | `character varying(30)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for customer_enquiries

- `customer_enquiries_pkey` `PRIMARY KEY (id)`
- `fk_customer_enquiries_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `CREATE UNIQUE INDEX customer_enquiries_pkey ON public.customer_enquiries USING btree (id)`

## customer_notes

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`customer_id` | `bigint` | No | — | —
`note` | `text` | Yes | — | —
`author_user_id` | `bigint` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for customer_notes

- `customer_notes_pkey` `PRIMARY KEY (id)`
- `fk_customer_notes_author_user_id` `FOREIGN KEY (author_user_id) REFERENCES identity_users(id)`
- `fk_customer_notes_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `CREATE UNIQUE INDEX customer_notes_pkey ON public.customer_notes USING btree (id)`

## customer_preferences

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`customer_id` | `bigint` | No | — | —
`preference_key` | `character varying(100)` | Yes | — | —
`preference_value` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for customer_preferences

- `customer_preferences_pkey` `PRIMARY KEY (id)`
- `fk_customer_preferences_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `CREATE UNIQUE INDEX customer_preferences_pkey ON public.customer_preferences USING btree (id)`

## customer_service_fees

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`fee_name` | `character varying(120)` | Yes | — | —
`amount` | `numeric(18,2)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for customer_service_fees

- `chk_customer_service_fees_amount` `CHECK ((amount >= (0)::numeric))`
- `customer_service_fees_pkey` `PRIMARY KEY (id)`
- `fk_customer_service_fees_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `CREATE UNIQUE INDEX customer_service_fees_pkey ON public.customer_service_fees USING btree (id)`

## customers

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`user_id` | `bigint` | Yes | — | —
`full_name` | `character varying(180)` | No | — | —
`mobile` | `character varying(30)` | Yes | — | —
`email` | `character varying(254)` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for customers

- `customers_pkey` `PRIMARY KEY (id)`
- `fk_customers_user_id` `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
- `CREATE UNIQUE INDEX customers_pkey ON public.customers USING btree (id)`
- `CREATE UNIQUE INDEX uq_customers_user ON public.customers USING btree (user_id) WHERE (user_id IS NOT NULL)`

## districts

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`state_id` | `bigint` | Yes | — | —
`district_name` | `character varying(120)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for districts

- `districts_pkey` `PRIMARY KEY (id)`
- `fk_districts_state_id` `FOREIGN KEY (state_id) REFERENCES states(id)`
- `CREATE UNIQUE INDEX districts_pkey ON public.districts USING btree (id)`

## document_links

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`document_id` | `bigint` | Yes | — | —
`entity_type` | `character varying(100)` | Yes | — | —
`entity_id` | `bigint` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for document_links

- `document_links_pkey` `PRIMARY KEY (id)`
- `fk_document_links_document_id` `FOREIGN KEY (document_id) REFERENCES documents(id)`
- `CREATE UNIQUE INDEX document_links_pkey ON public.document_links USING btree (id)`

## document_types

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`type_code` | `character varying(100)` | Yes | — | —
`description` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for document_types

- `document_types_pkey` `PRIMARY KEY (id)`
- `document_types_type_code_key` `UNIQUE (type_code)`
- `CREATE UNIQUE INDEX document_types_pkey ON public.document_types USING btree (id)`
- `CREATE UNIQUE INDEX document_types_type_code_key ON public.document_types USING btree (type_code)`

## documents

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`document_type_id` | `bigint` | Yes | — | —
`file_name` | `character varying(250)` | Yes | — | —
`storage_key` | `text` | Yes | — | —
`content_type` | `character varying(120)` | Yes | — | —
`uploaded_by` | `bigint` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for documents

- `documents_pkey` `PRIMARY KEY (id)`
- `fk_documents_document_type_id` `FOREIGN KEY (document_type_id) REFERENCES document_types(id)`
- `fk_documents_uploaded_by` `FOREIGN KEY (uploaded_by) REFERENCES identity_users(id)`
- `CREATE UNIQUE INDEX documents_pkey ON public.documents USING btree (id)`

## event_categories

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`category_name` | `character varying(120)` | No | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_categories

- `event_categories_category_name_key` `UNIQUE (category_name)`
- `event_categories_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX event_categories_pkey ON public.event_categories USING btree (id)`
- `CREATE UNIQUE INDEX event_categories_category_name_key ON public.event_categories USING btree (category_name)`

## event_documents

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`event_id` | `bigint` | Yes | — | —
`document_name` | `character varying(200)` | Yes | — | —
`storage_key` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_documents

- `event_documents_pkey` `PRIMARY KEY (id)`
- `fk_event_documents_event_id` `FOREIGN KEY (event_id) REFERENCES events(id)`
- `CREATE UNIQUE INDEX event_documents_pkey ON public.event_documents USING btree (id)`

## event_guest_groups

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`event_id` | `bigint` | Yes | — | —
`group_name` | `character varying(120)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_guest_groups

- `event_guest_groups_pkey` `PRIMARY KEY (id)`
- `fk_event_guest_groups_event_id` `FOREIGN KEY (event_id) REFERENCES events(id)`
- `CREATE UNIQUE INDEX event_guest_groups_pkey ON public.event_guest_groups USING btree (id)`

## event_guests

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`event_id` | `bigint` | Yes | — | —
`group_id` | `bigint` | Yes | — | —
`guest_name` | `character varying(160)` | Yes | — | —
`contact` | `character varying(40)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_guests

- `event_guests_pkey` `PRIMARY KEY (id)`
- `fk_event_guests_event_id` `FOREIGN KEY (event_id) REFERENCES events(id)`
- `fk_event_guests_group_id` `FOREIGN KEY (group_id) REFERENCES event_guest_groups(id)`
- `CREATE UNIQUE INDEX event_guests_pkey ON public.event_guests USING btree (id)`

## event_programmes

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`event_id` | `bigint` | Yes | — | —
`programme_name` | `character varying(180)` | Yes | — | —
`starts_at` | `timestamp with time zone` | Yes | — | —
`ends_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_programmes

- `event_programmes_pkey` `PRIMARY KEY (id)`
- `fk_event_programmes_event_id` `FOREIGN KEY (event_id) REFERENCES events(id)`
- `CREATE UNIQUE INDEX event_programmes_pkey ON public.event_programmes USING btree (id)`

## event_requirements

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`event_id` | `bigint` | Yes | — | —
`requirement_text` | `text` | Yes | — | —
`priority` | `character varying(30)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_requirements

- `event_requirements_pkey` `PRIMARY KEY (id)`
- `fk_event_requirements_event_id` `FOREIGN KEY (event_id) REFERENCES events(id)`
- `CREATE UNIQUE INDEX event_requirements_pkey ON public.event_requirements USING btree (id)`

## event_schedules

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`event_id` | `bigint` | Yes | — | —
`venue_space_id` | `bigint` | Yes | — | —
`starts_at` | `timestamp with time zone` | Yes | — | —
`ends_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_schedules

- `chk_event_schedules_dates` `CHECK ((ends_at > starts_at))`
- `event_schedules_pkey` `PRIMARY KEY (id)`
- `fk_event_schedules_event_id` `FOREIGN KEY (event_id) REFERENCES events(id)`
- `fk_event_schedules_venue_space_id` `FOREIGN KEY (venue_space_id) REFERENCES event_venue_spaces(id)`
- `CREATE UNIQUE INDEX event_schedules_pkey ON public.event_schedules USING btree (id)`
- `CREATE INDEX idx_event_schedules_event ON public.event_schedules USING btree (event_id)`

## event_service_assignments

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`event_id` | `bigint` | Yes | — | —
`service_id` | `bigint` | Yes | — | —
`quantity` | `numeric(12,2)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_service_assignments

- `event_service_assignments_pkey` `PRIMARY KEY (id)`
- `fk_event_service_assignments_event_id` `FOREIGN KEY (event_id) REFERENCES events(id)`
- `fk_event_service_assignments_service_id` `FOREIGN KEY (service_id) REFERENCES services(id)`
- `CREATE UNIQUE INDEX event_service_assignments_pkey ON public.event_service_assignments USING btree (id)`

## event_status_history

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`event_id` | `bigint` | Yes | — | —
`previous_status` | `character varying(40)` | Yes | — | —
`new_status` | `character varying(40)` | Yes | — | —
`changed_by` | `bigint` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_status_history

- `event_status_history_pkey` `PRIMARY KEY (id)`
- `fk_event_status_history_changed_by` `FOREIGN KEY (changed_by) REFERENCES identity_users(id)`
- `fk_event_status_history_event_id` `FOREIGN KEY (event_id) REFERENCES events(id)`
- `CREATE UNIQUE INDEX event_status_history_pkey ON public.event_status_history USING btree (id)`

## event_types

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`type_name` | `character varying(120)` | No | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_types

- `event_types_pkey` `PRIMARY KEY (id)`
- `event_types_type_name_key` `UNIQUE (type_name)`
- `CREATE UNIQUE INDEX event_types_pkey ON public.event_types USING btree (id)`
- `CREATE UNIQUE INDEX event_types_type_name_key ON public.event_types USING btree (type_name)`

## event_vendor_assignments

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`event_id` | `bigint` | Yes | — | —
`vendor_id` | `bigint` | Yes | — | —
`service_id` | `bigint` | Yes | — | —
`status` | `character varying(30)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_vendor_assignments

- `event_vendor_assignments_pkey` `PRIMARY KEY (id)`
- `fk_event_vendor_assignments_event_id` `FOREIGN KEY (event_id) REFERENCES events(id)`
- `fk_event_vendor_assignments_service_id` `FOREIGN KEY (service_id) REFERENCES services(id)`
- `fk_event_vendor_assignments_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `CREATE UNIQUE INDEX event_vendor_assignments_pkey ON public.event_vendor_assignments USING btree (id)`

## event_venue_spaces

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`venue_id` | `bigint` | Yes | — | —
`space_name` | `character varying(150)` | Yes | — | —
`capacity` | `integer` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_venue_spaces

- `event_venue_spaces_pkey` `PRIMARY KEY (id)`
- `fk_event_venue_spaces_venue_id` `FOREIGN KEY (venue_id) REFERENCES event_venues(id)`
- `CREATE UNIQUE INDEX event_venue_spaces_pkey ON public.event_venue_spaces USING btree (id)`

## event_venues

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | Yes | — | —
`venue_name` | `character varying(180)` | Yes | — | —
`address` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for event_venues

- `event_venues_pkey` `PRIMARY KEY (id)`
- `fk_event_venues_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `CREATE UNIQUE INDEX event_venues_pkey ON public.event_venues USING btree (id)`

## events

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`customer_id` | `bigint` | Yes | — | —
`event_type_id` | `bigint` | Yes | — | —
`category_id` | `bigint` | Yes | — | —
`event_name` | `character varying(200)` | Yes | — | —
`status` | `character varying(40)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for events

- `events_pkey` `PRIMARY KEY (id)`
- `fk_events_category_id` `FOREIGN KEY (category_id) REFERENCES event_categories(id)`
- `fk_events_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `fk_events_event_type_id` `FOREIGN KEY (event_type_id) REFERENCES event_types(id)`
- `CREATE UNIQUE INDEX events_pkey ON public.events USING btree (id)`
- `CREATE INDEX idx_events_customer ON public.events USING btree (customer_id)`

## financial_adjustments

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`transaction_id` | `bigint` | Yes | — | —
`booking_id` | `bigint` | Yes | — | —
`amount` | `numeric(18,2)` | Yes | — | —
`reason` | `text` | Yes | — | —
`approved_by` | `bigint` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for financial_adjustments

- `financial_adjustments_pkey` `PRIMARY KEY (id)`
- `fk_financial_adjustments_approved_by` `FOREIGN KEY (approved_by) REFERENCES identity_users(id)`
- `fk_financial_adjustments_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_financial_adjustments_transaction_id` `FOREIGN KEY (transaction_id) REFERENCES financial_transactions(id)`
- `CREATE UNIQUE INDEX financial_adjustments_pkey ON public.financial_adjustments USING btree (id)`

## financial_transactions

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`payment_id` | `bigint` | Yes | — | —
`transaction_type` | `character varying(50)` | Yes | — | —
`amount` | `numeric(18,2)` | Yes | — | —
`currency_code` | `character varying(3)` | Yes | — | —
`occurred_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for financial_transactions

- `financial_transactions_pkey` `PRIMARY KEY (id)`
- `fk_financial_transactions_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_financial_transactions_payment_id` `FOREIGN KEY (payment_id) REFERENCES payment_records(id)`
- `CREATE UNIQUE INDEX financial_transactions_pkey ON public.financial_transactions USING btree (id)`

## identity_login_history

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`user_id` | `bigint` | Yes | — | —
`succeeded` | `boolean` | Yes | — | —
`ip_address` | `inet` | Yes | — | —
`occurred_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_login_history

- `fk_identity_login_history_user_id` `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
- `identity_login_history_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX identity_login_history_pkey ON public.identity_login_history USING btree (id)`

## identity_permissions

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`permission_code` | `character varying(150)` | No | — | —
`description` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_permissions

- `identity_permissions_permission_code_key` `UNIQUE (permission_code)`
- `identity_permissions_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX identity_permissions_pkey ON public.identity_permissions USING btree (id)`
- `CREATE UNIQUE INDEX identity_permissions_permission_code_key ON public.identity_permissions USING btree (permission_code)`

## identity_role_claims

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`role_id` | `bigint` | No | — | —
`claim_type` | `character varying(150)` | Yes | — | —
`claim_value` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_role_claims

- `fk_identity_role_claims_role_id` `FOREIGN KEY (role_id) REFERENCES identity_roles(id)`
- `identity_role_claims_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX identity_role_claims_pkey ON public.identity_role_claims USING btree (id)`

## identity_role_permissions

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`role_id` | `bigint` | No | — | —
`permission_id` | `bigint` | No | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_role_permissions

- `fk_identity_role_permissions_permission_id` `FOREIGN KEY (permission_id) REFERENCES identity_permissions(id)`
- `fk_identity_role_permissions_role_id` `FOREIGN KEY (role_id) REFERENCES identity_roles(id)`
- `identity_role_permissions_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX identity_role_permissions_pkey ON public.identity_role_permissions USING btree (id)`

## identity_roles

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`role_name` | `character varying(100)` | No | — | —
`description` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_roles

- `identity_roles_pkey` `PRIMARY KEY (id)`
- `identity_roles_role_name_key` `UNIQUE (role_name)`
- `CREATE UNIQUE INDEX identity_roles_pkey ON public.identity_roles USING btree (id)`
- `CREATE UNIQUE INDEX identity_roles_role_name_key ON public.identity_roles USING btree (role_name)`

## identity_security_events

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`user_id` | `bigint` | Yes | — | —
`event_type` | `character varying(100)` | Yes | — | —
`details` | `jsonb` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_security_events

- `fk_identity_security_events_user_id` `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
- `identity_security_events_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX identity_security_events_pkey ON public.identity_security_events USING btree (id)`

## identity_user_claims

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`user_id` | `bigint` | No | — | —
`claim_type` | `character varying(150)` | Yes | — | —
`claim_value` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_user_claims

- `fk_identity_user_claims_user_id` `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
- `identity_user_claims_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX identity_user_claims_pkey ON public.identity_user_claims USING btree (id)`

## identity_user_logins

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`user_id` | `bigint` | No | — | —
`provider` | `character varying(100)` | Yes | — | —
`provider_key` | `character varying(250)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_user_logins

- `fk_identity_user_logins_user_id` `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
- `identity_user_logins_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX identity_user_logins_pkey ON public.identity_user_logins USING btree (id)`

## identity_user_roles

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`user_id` | `bigint` | No | — | —
`role_id` | `bigint` | No | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_user_roles

- `fk_identity_user_roles_role_id` `FOREIGN KEY (role_id) REFERENCES identity_roles(id)`
- `fk_identity_user_roles_user_id` `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
- `identity_user_roles_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX identity_user_roles_pkey ON public.identity_user_roles USING btree (id)`

## identity_user_sessions

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`user_id` | `bigint` | No | — | —
`session_hash` | `text` | Yes | — | —
`expires_at` | `timestamp with time zone` | Yes | — | —
`revoked_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_user_sessions

- `fk_identity_user_sessions_user_id` `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
- `identity_user_sessions_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX identity_user_sessions_pkey ON public.identity_user_sessions USING btree (id)`

## identity_user_tokens

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`user_id` | `bigint` | No | — | —
`provider` | `character varying(100)` | Yes | — | —
`token_name` | `character varying(100)` | Yes | — | —
`token_value` | `text` | Yes | — | —
`expires_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_user_tokens

- `fk_identity_user_tokens_user_id` `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
- `identity_user_tokens_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX identity_user_tokens_pkey ON public.identity_user_tokens USING btree (id)`

## identity_users

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`email` | `character varying(254)` | Yes | — | —
`password_hash` | `text` | Yes | — | —
`display_name` | `character varying(160)` | Yes | — | —
`phone` | `character varying(30)` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for identity_users

- `identity_users_email_key` `UNIQUE (email)`
- `identity_users_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX identity_users_pkey ON public.identity_users USING btree (id)`
- `CREATE UNIQUE INDEX identity_users_email_key ON public.identity_users USING btree (email)`

## invoice_items

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`invoice_id` | `bigint` | Yes | — | —
`description` | `text` | Yes | — | —
`quantity` | `numeric(12,2)` | Yes | — | —
`unit_price` | `numeric(18,2)` | Yes | — | —
`amount` | `numeric(18,2)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for invoice_items

- `chk_invoice_items_amount` `CHECK ((amount >= (0)::numeric))`
- `fk_invoice_items_invoice_id` `FOREIGN KEY (invoice_id) REFERENCES invoices(id)`
- `invoice_items_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX invoice_items_pkey ON public.invoice_items USING btree (id)`

## invoices

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`booking_id` | `bigint` | Yes | — | —
`customer_id` | `bigint` | Yes | — | —
`invoice_number` | `character varying(80)` | Yes | — | —
`issued_on` | `date` | Yes | — | —
`status` | `character varying(40)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for invoices

- `fk_invoices_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_invoices_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `invoices_invoice_number_key` `UNIQUE (invoice_number)`
- `invoices_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX invoices_pkey ON public.invoices USING btree (id)`
- `CREATE UNIQUE INDEX invoices_invoice_number_key ON public.invoices USING btree (invoice_number)`
- `CREATE UNIQUE INDEX uq_invoice_number ON public.invoices USING btree (invoice_number) WHERE (invoice_number IS NOT NULL)`

## locations

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`district_id` | `bigint` | Yes | — | —
`location_name` | `character varying(150)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for locations

- `fk_locations_district_id` `FOREIGN KEY (district_id) REFERENCES districts(id)`
- `locations_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX locations_pkey ON public.locations USING btree (id)`

## notification_delivery_history

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`recipient_id` | `bigint` | Yes | — | —
`delivery_status` | `character varying(40)` | Yes | — | —
`provider_reference` | `character varying(200)` | Yes | — | —
`attempted_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for notification_delivery_history

- `fk_notification_delivery_history_recipient_id` `FOREIGN KEY (recipient_id) REFERENCES notification_recipients(id)`
- `notification_delivery_history_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX notification_delivery_history_pkey ON public.notification_delivery_history USING btree (id)`

## notification_preferences

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`customer_id` | `bigint` | Yes | — | —
`channel` | `character varying(30)` | Yes | — | —
`is_enabled` | `boolean` | Yes | — | `true`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for notification_preferences

- `fk_notification_preferences_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `notification_preferences_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX notification_preferences_pkey ON public.notification_preferences USING btree (id)`

## notification_recipients

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`notification_id` | `bigint` | Yes | — | —
`customer_id` | `bigint` | Yes | — | —
`destination` | `character varying(254)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for notification_recipients

- `fk_notification_recipients_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `fk_notification_recipients_notification_id` `FOREIGN KEY (notification_id) REFERENCES notifications(id)`
- `notification_recipients_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX notification_recipients_pkey ON public.notification_recipients USING btree (id)`

## notification_templates

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`template_code` | `character varying(120)` | Yes | — | —
`channel` | `character varying(30)` | Yes | — | —
`subject` | `character varying(200)` | Yes | — | —
`body` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for notification_templates

- `notification_templates_pkey` `PRIMARY KEY (id)`
- `notification_templates_template_code_key` `UNIQUE (template_code)`
- `CREATE UNIQUE INDEX notification_templates_pkey ON public.notification_templates USING btree (id)`
- `CREATE UNIQUE INDEX notification_templates_template_code_key ON public.notification_templates USING btree (template_code)`

## notifications

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`template_id` | `bigint` | Yes | — | —
`channel` | `character varying(30)` | Yes | — | —
`status` | `character varying(30)` | Yes | — | —
`scheduled_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for notifications

- `fk_notifications_template_id` `FOREIGN KEY (template_id) REFERENCES notification_templates(id)`
- `notifications_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX notifications_pkey ON public.notifications USING btree (id)`
- `CREATE INDEX idx_notifications_template ON public.notifications USING btree (template_id)`

## payment_allocations

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`payment_id` | `bigint` | Yes | — | —
`booking_item_id` | `bigint` | Yes | — | —
`booking_id` | `bigint` | Yes | — | —
`allocated_amount` | `numeric(18,2)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for payment_allocations

- `chk_payment_allocations_amount` `CHECK ((allocated_amount > (0)::numeric))`
- `fk_payment_allocations_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_payment_allocations_booking_item_id` `FOREIGN KEY (booking_item_id) REFERENCES booking_items(id)`
- `fk_payment_allocations_payment_id` `FOREIGN KEY (payment_id) REFERENCES payment_records(id)`
- `payment_allocations_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX payment_allocations_pkey ON public.payment_allocations USING btree (id)`
- `CREATE INDEX idx_payment_allocations_payment ON public.payment_allocations USING btree (payment_id)`

## payment_methods

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`method_code` | `character varying(50)` | Yes | — | —
`method_name` | `character varying(100)` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for payment_methods

- `payment_methods_method_code_key` `UNIQUE (method_code)`
- `payment_methods_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX payment_methods_pkey ON public.payment_methods USING btree (id)`
- `CREATE UNIQUE INDEX payment_methods_method_code_key ON public.payment_methods USING btree (method_code)`
- `CREATE UNIQUE INDEX uq_payment_method_code ON public.payment_methods USING btree (method_code) WHERE (method_code IS NOT NULL)`

## payment_records

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`customer_id` | `bigint` | Yes | — | —
`booking_id` | `bigint` | Yes | — | —
`payment_method_id` | `bigint` | Yes | — | —
`amount` | `numeric(18,2)` | Yes | — | —
`currency_code` | `character varying(3)` | Yes | — | —
`status` | `character varying(40)` | Yes | — | —
`external_reference` | `character varying(200)` | Yes | — | —
`paid_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for payment_records

- `chk_payment_records_amount` `CHECK ((amount >= (0)::numeric))`
- `fk_payment_records_booking_id` `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
- `fk_payment_records_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `fk_payment_records_payment_method_id` `FOREIGN KEY (payment_method_id) REFERENCES payment_methods(id)`
- `payment_records_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX payment_records_pkey ON public.payment_records USING btree (id)`
- `CREATE INDEX idx_payment_records_booking ON public.payment_records USING btree (booking_id)`

## refunds

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`payment_id` | `bigint` | Yes | — | —
`amount` | `numeric(18,2)` | Yes | — | —
`status` | `character varying(40)` | Yes | — | —
`reason` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for refunds

- `chk_refunds_amount` `CHECK ((amount > (0)::numeric))`
- `fk_refunds_payment_id` `FOREIGN KEY (payment_id) REFERENCES payment_records(id)`
- `refunds_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX refunds_pkey ON public.refunds USING btree (id)`

## review_moderation_history

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`review_id` | `bigint` | Yes | — | —
`action` | `character varying(40)` | Yes | — | —
`moderator_user_id` | `bigint` | Yes | — | —
`reason` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for review_moderation_history

- `fk_review_moderation_history_moderator_user_id` `FOREIGN KEY (moderator_user_id) REFERENCES identity_users(id)`
- `fk_review_moderation_history_review_id` `FOREIGN KEY (review_id) REFERENCES reviews(id)`
- `review_moderation_history_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX review_moderation_history_pkey ON public.review_moderation_history USING btree (id)`

## review_ratings

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`review_id` | `bigint` | Yes | — | —
`criterion` | `character varying(100)` | Yes | — | —
`rating` | `smallint` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for review_ratings

- `chk_review_ratings_rating` `CHECK (((rating >= 1) AND (rating <= 5)))`
- `fk_review_ratings_review_id` `FOREIGN KEY (review_id) REFERENCES reviews(id)`
- `review_ratings_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX review_ratings_pkey ON public.review_ratings USING btree (id)`

## review_responses

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`review_id` | `bigint` | Yes | — | —
`vendor_id` | `bigint` | Yes | — | —
`responder_user_id` | `bigint` | Yes | — | —
`response_text` | `text` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for review_responses

- `fk_review_responses_responder_user_id` `FOREIGN KEY (responder_user_id) REFERENCES identity_users(id)`
- `fk_review_responses_review_id` `FOREIGN KEY (review_id) REFERENCES reviews(id)`
- `fk_review_responses_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `review_responses_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX review_responses_pkey ON public.review_responses USING btree (id)`

## reviews

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`customer_id` | `bigint` | Yes | — | —
`booking_item_id` | `bigint` | Yes | — | —
`vendor_id` | `bigint` | Yes | — | —
`rating` | `smallint` | Yes | — | —
`review_text` | `text` | Yes | — | —
`status` | `character varying(30)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for reviews

- `chk_reviews_rating` `CHECK (((rating >= 1) AND (rating <= 5)))`
- `fk_reviews_booking_item_id` `FOREIGN KEY (booking_item_id) REFERENCES booking_items(id)`
- `fk_reviews_customer_id` `FOREIGN KEY (customer_id) REFERENCES customers(id)`
- `fk_reviews_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `reviews_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX reviews_pkey ON public.reviews USING btree (id)`
- `CREATE INDEX idx_reviews_vendor ON public.reviews USING btree (vendor_id)`

## scheduled_jobs

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`job_code` | `character varying(150)` | Yes | — | —
`cron_expression` | `character varying(100)` | Yes | — | —
`next_run_at` | `timestamp with time zone` | Yes | — | —
`is_enabled` | `boolean` | Yes | — | `true`
`last_status` | `character varying(40)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for scheduled_jobs

- `scheduled_jobs_job_code_key` `UNIQUE (job_code)`
- `scheduled_jobs_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX scheduled_jobs_pkey ON public.scheduled_jobs USING btree (id)`
- `CREATE UNIQUE INDEX scheduled_jobs_job_code_key ON public.scheduled_jobs USING btree (job_code)`

## service_availability

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`service_id` | `bigint` | Yes | — | —
`availability_date` | `date` | Yes | — | —
`capacity` | `integer` | Yes | — | —
`status` | `character varying(30)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for service_availability

- `chk_service_availability_capacity` `CHECK ((capacity >= 0))`
- `fk_service_availability_service_id` `FOREIGN KEY (service_id) REFERENCES services(id)`
- `service_availability_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX service_availability_pkey ON public.service_availability USING btree (id)`

## service_categories

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`category_name` | `character varying(150)` | No | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for service_categories

- `service_categories_category_name_key` `UNIQUE (category_name)`
- `service_categories_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX service_categories_pkey ON public.service_categories USING btree (id)`
- `CREATE UNIQUE INDEX service_categories_category_name_key ON public.service_categories USING btree (category_name)`

## service_media

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`service_id` | `bigint` | Yes | — | —
`media_url` | `text` | Yes | — | —
`media_type` | `character varying(40)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for service_media

- `fk_service_media_service_id` `FOREIGN KEY (service_id) REFERENCES services(id)`
- `service_media_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX service_media_pkey ON public.service_media USING btree (id)`

## service_package_items

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`package_id` | `bigint` | Yes | — | —
`service_id` | `bigint` | Yes | — | —
`variant_id` | `bigint` | Yes | — | —
`quantity` | `numeric(12,2)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for service_package_items

- `fk_service_package_items_package_id` `FOREIGN KEY (package_id) REFERENCES service_packages(id)`
- `fk_service_package_items_service_id` `FOREIGN KEY (service_id) REFERENCES services(id)`
- `fk_service_package_items_variant_id` `FOREIGN KEY (variant_id) REFERENCES service_variants(id)`
- `service_package_items_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX service_package_items_pkey ON public.service_package_items USING btree (id)`

## service_packages

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`package_name` | `character varying(180)` | Yes | — | —
`description` | `text` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for service_packages

- `service_packages_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX service_packages_pkey ON public.service_packages USING btree (id)`

## service_pricing

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`service_id` | `bigint` | Yes | — | —
`variant_id` | `bigint` | Yes | — | —
`amount` | `numeric(18,2)` | Yes | — | —
`currency_code` | `character varying(3)` | Yes | — | —
`valid_from` | `date` | Yes | — | —
`valid_to` | `date` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for service_pricing

- `chk_service_pricing_amount` `CHECK ((amount >= (0)::numeric))`
- `fk_service_pricing_service_id` `FOREIGN KEY (service_id) REFERENCES services(id)`
- `fk_service_pricing_variant_id` `FOREIGN KEY (variant_id) REFERENCES service_variants(id)`
- `service_pricing_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX service_pricing_pkey ON public.service_pricing USING btree (id)`

## service_variants

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`service_id` | `bigint` | Yes | — | —
`variant_name` | `character varying(150)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for service_variants

- `fk_service_variants_service_id` `FOREIGN KEY (service_id) REFERENCES services(id)`
- `service_variants_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX service_variants_pkey ON public.service_variants USING btree (id)`

## services

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`category_id` | `bigint` | Yes | — | —
`service_name` | `character varying(180)` | Yes | — | —
`description` | `text` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for services

- `fk_services_category_id` `FOREIGN KEY (category_id) REFERENCES service_categories(id)`
- `services_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX services_pkey ON public.services USING btree (id)`

## states

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`country_id` | `bigint` | Yes | — | —
`state_name` | `character varying(120)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for states

- `fk_states_country_id` `FOREIGN KEY (country_id) REFERENCES countries(id)`
- `states_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX states_pkey ON public.states USING btree (id)`

## system_error_logs

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`error_code` | `character varying(100)` | Yes | — | —
`message` | `text` | Yes | — | —
`stack_trace` | `text` | Yes | — | —
`context` | `jsonb` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for system_error_logs

- `system_error_logs_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX system_error_logs_pkey ON public.system_error_logs USING btree (id)`

## system_features

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`module_id` | `bigint` | Yes | — | —
`feature_code` | `character varying(120)` | Yes | — | —
`is_enabled` | `boolean` | Yes | — | `false`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for system_features

- `fk_system_features_module_id` `FOREIGN KEY (module_id) REFERENCES system_modules(id)`
- `system_features_feature_code_key` `UNIQUE (feature_code)`
- `system_features_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX system_features_pkey ON public.system_features USING btree (id)`
- `CREATE UNIQUE INDEX system_features_feature_code_key ON public.system_features USING btree (feature_code)`

## system_modules

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`module_code` | `character varying(100)` | Yes | — | —
`is_enabled` | `boolean` | Yes | — | `true`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for system_modules

- `system_modules_module_code_key` `UNIQUE (module_code)`
- `system_modules_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX system_modules_pkey ON public.system_modules USING btree (id)`
- `CREATE UNIQUE INDEX system_modules_module_code_key ON public.system_modules USING btree (module_code)`

## system_settings

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`setting_key` | `character varying(160)` | Yes | — | —
`setting_value` | `jsonb` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for system_settings

- `system_settings_pkey` `PRIMARY KEY (id)`
- `system_settings_setting_key_key` `UNIQUE (setting_key)`
- `CREATE UNIQUE INDEX system_settings_pkey ON public.system_settings USING btree (id)`
- `CREATE UNIQUE INDEX system_settings_setting_key_key ON public.system_settings USING btree (setting_key)`

## vendor_addresses

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | No | — | —
`address_line` | `text` | Yes | — | —
`city` | `character varying(120)` | Yes | — | —
`district` | `character varying(120)` | Yes | — | —
`state` | `character varying(120)` | Yes | — | —
`pincode` | `character varying(12)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_addresses

- `fk_vendor_addresses_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_addresses_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_addresses_pkey ON public.vendor_addresses USING btree (id)`

## vendor_availability

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | No | — | —
`availability_date` | `date` | Yes | — | —
`status` | `character varying(30)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_availability

- `fk_vendor_availability_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_availability_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_availability_pkey ON public.vendor_availability USING btree (id)`

## vendor_bank_accounts

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | No | — | —
`account_holder` | `character varying(180)` | Yes | — | —
`bank_name` | `character varying(180)` | Yes | — | —
`account_reference_encrypted` | `text` | Yes | — | —
`ifsc` | `character varying(20)` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_bank_accounts

- `fk_vendor_bank_accounts_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_bank_accounts_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_bank_accounts_pkey ON public.vendor_bank_accounts USING btree (id)`

## vendor_categories

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`category_name` | `character varying(120)` | No | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_categories

- `vendor_categories_category_name_key` `UNIQUE (category_name)`
- `vendor_categories_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_categories_pkey ON public.vendor_categories USING btree (id)`
- `CREATE UNIQUE INDEX vendor_categories_category_name_key ON public.vendor_categories USING btree (category_name)`

## vendor_category_assignments

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | No | — | —
`category_id` | `bigint` | No | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_category_assignments

- `fk_vendor_category_assignments_category_id` `FOREIGN KEY (category_id) REFERENCES vendor_categories(id)`
- `fk_vendor_category_assignments_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_category_assignments_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_category_assignments_pkey ON public.vendor_category_assignments USING btree (id)`

## vendor_commissions

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | Yes | — | —
`booking_item_id` | `bigint` | Yes | — | —
`commission_amount` | `numeric(18,2)` | Yes | — | —
`status` | `character varying(40)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_commissions

- `chk_vendor_commissions_amount` `CHECK ((commission_amount >= (0)::numeric))`
- `fk_vendor_commissions_booking_item_id` `FOREIGN KEY (booking_item_id) REFERENCES booking_items(id)`
- `fk_vendor_commissions_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_commissions_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_commissions_pkey ON public.vendor_commissions USING btree (id)`

## vendor_contacts

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | No | — | —
`contact_name` | `character varying(160)` | Yes | — | —
`mobile` | `character varying(30)` | Yes | — | —
`email` | `character varying(254)` | Yes | — | —
`is_primary` | `boolean` | Yes | — | `false`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_contacts

- `fk_vendor_contacts_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_contacts_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_contacts_pkey ON public.vendor_contacts USING btree (id)`

## vendor_documents

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | No | — | —
`document_type` | `character varying(100)` | Yes | — | —
`storage_key` | `text` | Yes | — | —
`verification_status` | `character varying(30)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_documents

- `fk_vendor_documents_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_documents_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_documents_pkey ON public.vendor_documents USING btree (id)`

## vendor_service_areas

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | No | — | —
`area_name` | `character varying(150)` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_service_areas

- `fk_vendor_service_areas_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_service_areas_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_service_areas_pkey ON public.vendor_service_areas USING btree (id)`

## vendor_service_offerings

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | Yes | — | —
`service_id` | `bigint` | Yes | — | —
`is_active` | `boolean` | Yes | — | `true`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_service_offerings

- `fk_vendor_service_offerings_service_id` `FOREIGN KEY (service_id) REFERENCES services(id)`
- `fk_vendor_service_offerings_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_service_offerings_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_service_offerings_pkey ON public.vendor_service_offerings USING btree (id)`
- `CREATE INDEX idx_vendor_service_offerings_vendor ON public.vendor_service_offerings USING btree (vendor_id)`

## vendor_settlements

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | Yes | — | —
`amount` | `numeric(18,2)` | Yes | — | —
`currency_code` | `character varying(3)` | Yes | — | —
`status` | `character varying(40)` | Yes | — | —
`settled_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_settlements

- `chk_vendor_settlements_amount` `CHECK ((amount >= (0)::numeric))`
- `fk_vendor_settlements_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_settlements_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_settlements_pkey ON public.vendor_settlements USING btree (id)`

## vendor_status_history

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | No | — | —
`previous_status` | `character varying(40)` | Yes | — | —
`new_status` | `character varying(40)` | Yes | — | —
`changed_by` | `bigint` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_status_history

- `fk_vendor_status_history_changed_by` `FOREIGN KEY (changed_by) REFERENCES identity_users(id)`
- `fk_vendor_status_history_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_status_history_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_status_history_pkey ON public.vendor_status_history USING btree (id)`

## vendor_verification

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_id` | `bigint` | No | — | —
`reviewed_by` | `bigint` | Yes | — | —
`decision` | `character varying(30)` | Yes | — | —
`remarks` | `text` | Yes | — | —
`reviewed_at` | `timestamp with time zone` | Yes | — | —
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendor_verification

- `fk_vendor_verification_reviewed_by` `FOREIGN KEY (reviewed_by) REFERENCES identity_users(id)`
- `fk_vendor_verification_vendor_id` `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
- `vendor_verification_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendor_verification_pkey ON public.vendor_verification USING btree (id)`

## vendors

Column | PostgreSQL type | Nullable | Identity | Default or expression
---|---|---|---|---
`id` | `bigint` | No | BY DEFAULT | —
`vendor_name` | `character varying(200)` | No | — | —
`owner_user_id` | `bigint` | Yes | — | —
`registration_status` | `character varying(40)` | Yes | — | —
`is_active` | `boolean` | Yes | — | `false`
`created_at` | `timestamp with time zone` | No | — | `CURRENT_TIMESTAMP`
`updated_at` | `timestamp with time zone` | Yes | — | —

### Constraints and indexes for vendors

- `fk_vendors_owner_user_id` `FOREIGN KEY (owner_user_id) REFERENCES identity_users(id)`
- `vendors_pkey` `PRIMARY KEY (id)`
- `CREATE UNIQUE INDEX vendors_pkey ON public.vendors USING btree (id)`
