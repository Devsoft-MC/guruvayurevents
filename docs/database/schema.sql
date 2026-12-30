--
-- PostgreSQL database dump
--

\restrict 1TtpWsmS0mV4tzQzGtuph3gJ0hxDH0u2YAqkJd6gLEqciAvluBhH782Cs9GPeuB

-- Dumped from database version 18.7 (Debian 18.7-1.pgdg12+5)
-- Dumped by pg_dump version 18.7 (Debian 18.7-1.pgdg12+5)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: btree_gist; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;


--
-- Name: EXTENSION btree_gist; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION btree_gist IS 'support for indexing common datatypes in GiST';


--
-- Name: release_accommodation_rooms(bigint, date, date, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.release_accommodation_rooms(p_room_type_id bigint, p_check_in date, p_check_out date, p_quantity integer) RETURNS boolean
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_expected_days INTEGER;
    v_updated_days INTEGER;
BEGIN

    -- Validate parameters
    IF p_room_type_id IS NULL
       OR p_check_in IS NULL
       OR p_check_out IS NULL
       OR p_check_out <= p_check_in
       OR p_quantity IS NULL
       OR p_quantity <= 0
    THEN
        RAISE EXCEPTION 'Invalid room release parameters';
    END IF;

    v_expected_days := p_check_out - p_check_in;

    -- Restore reserved inventory
    UPDATE public.accommodation_room_availability
    SET
        available_rooms = available_rooms + p_quantity,
        updated_at = CURRENT_TIMESTAMP
    WHERE room_type_id = p_room_type_id
      AND availability_date >= p_check_in
      AND availability_date < p_check_out
      AND available_rooms + blocked_rooms + p_quantity <= total_rooms;

    GET DIAGNOSTICS v_updated_days = ROW_COUNT;

    -- Ensure every date was updated
    IF v_updated_days <> v_expected_days THEN
        RAISE EXCEPTION
            'Unable to release rooms: inventory records missing or capacity exceeded';
    END IF;

    RETURN TRUE;

END;
$$;


--
-- Name: reserve_accommodation_rooms(bigint, date, date, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.reserve_accommodation_rooms(p_room_type_id bigint, p_check_in date, p_check_out date, p_quantity integer) RETURNS boolean
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_expected_days INTEGER;
    v_updated_days INTEGER;
BEGIN

    IF p_room_type_id IS NULL
       OR p_check_in IS NULL
       OR p_check_out IS NULL
       OR p_check_out <= p_check_in
       OR p_quantity IS NULL
       OR p_quantity <= 0
    THEN
        RAISE EXCEPTION 'Invalid reservation parameters';
    END IF;

    v_expected_days := p_check_out - p_check_in;

    UPDATE public.accommodation_room_availability
    SET
        available_rooms = available_rooms - p_quantity,
        updated_at = CURRENT_TIMESTAMP
    WHERE room_type_id = p_room_type_id
      AND availability_date >= p_check_in
      AND availability_date < p_check_out
      AND available_rooms >= p_quantity
      AND is_available = TRUE;

    GET DIAGNOSTICS v_updated_days = ROW_COUNT;

    IF v_updated_days <> v_expected_days THEN
        RAISE EXCEPTION
            'Insufficient availability or missing inventory dates';
    END IF;

    RETURN TRUE;

END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: accommodation_amenity; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_amenity (
    amenity_id bigint NOT NULL,
    amenity_name character varying(150) NOT NULL,
    amenity_category character varying(100),
    description text,
    icon_name character varying(100),
    is_active boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone
);


--
-- Name: accommodation_amenity_amenity_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_amenity ALTER COLUMN amenity_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_amenity_amenity_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_availability_verification; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_availability_verification (
    verification_id bigint CONSTRAINT accommodation_availability_verificatio_verification_id_not_null NOT NULL,
    property_id bigint NOT NULL,
    room_type_id bigint,
    unit_id bigint,
    verification_date timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    verification_status character varying(50) DEFAULT 'Needs Verification'::character varying,
    verified_by character varying(150),
    verification_method character varying(50),
    next_verification_due_at timestamp with time zone,
    remarks text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- Name: accommodation_availability_verification_verification_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_availability_verification ALTER COLUMN verification_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.accommodation_availability_verification_verification_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_booking; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_booking (
    booking_id bigint NOT NULL,
    booking_reference character varying(50),
    guest_id bigint NOT NULL,
    property_id bigint NOT NULL,
    unit_id bigint,
    check_in_date date NOT NULL,
    check_out_date date NOT NULL,
    number_of_adults integer DEFAULT 1,
    number_of_children integer DEFAULT 0,
    booking_status character varying(30) DEFAULT 'Pending'::character varying,
    booking_source character varying(50),
    special_requests text,
    admin_remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone,
    booking_item_id bigint,
    room_type_id bigint,
    agreed_total numeric(18,2),
    currency character varying(3) DEFAULT 'INR'::character varying,
    pricing_snapshot jsonb,
    cancellation_policy_snapshot jsonb,
    CONSTRAINT chk_accommodation_agreed_total CHECK ((agreed_total >= (0)::numeric)),
    CONSTRAINT chk_accommodation_booking_dates CHECK ((check_out_date > check_in_date)),
    CONSTRAINT chk_accommodation_dates_final CHECK ((check_out_date > check_in_date))
);


--
-- Name: accommodation_booking_allocation; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_booking_allocation (
    allocation_id bigint NOT NULL,
    booking_id bigint NOT NULL,
    room_type_id bigint,
    unit_id bigint,
    allocated_quantity integer DEFAULT 1,
    allocation_start date NOT NULL,
    allocation_end date NOT NULL,
    allocation_status character varying(50) DEFAULT 'Held'::character varying,
    allocated_by character varying(150),
    allocated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    remarks text,
    CONSTRAINT chk_allocation_dates CHECK ((allocation_end > allocation_start)),
    CONSTRAINT chk_allocation_quantity CHECK ((allocated_quantity > 0)),
    CONSTRAINT chk_allocation_resource CHECK ((((room_type_id IS NOT NULL) AND (unit_id IS NULL)) OR ((room_type_id IS NULL) AND (unit_id IS NOT NULL)))),
    CONSTRAINT chk_allocation_status CHECK (((allocation_status)::text = ANY ((ARRAY['Held'::character varying, 'Confirmed'::character varying, 'Released'::character varying, 'Cancelled'::character varying])::text[]))),
    CONSTRAINT chk_allocation_unit_quantity CHECK (((unit_id IS NULL) OR (allocated_quantity = 1)))
);


--
-- Name: accommodation_booking_allocation_allocation_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_booking_allocation ALTER COLUMN allocation_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.accommodation_booking_allocation_allocation_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_booking_booking_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_booking ALTER COLUMN booking_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_booking_booking_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_booking_coordination; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_booking_coordination (
    coordination_id bigint NOT NULL,
    booking_id bigint NOT NULL,
    coordination_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    contact_type character varying(30),
    contacted_person character varying(150),
    contact_number character varying(20),
    communication_method character varying(30) DEFAULT 'Phone'::character varying,
    coordination_status character varying(50),
    discussion_summary text,
    next_followup_date timestamp without time zone,
    assigned_staff character varying(150),
    remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- Name: accommodation_booking_coordination_coordination_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_booking_coordination ALTER COLUMN coordination_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_booking_coordination_coordination_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_booking_fee; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_booking_fee (
    fee_id bigint NOT NULL,
    booking_id bigint NOT NULL,
    fee_type character varying(30) NOT NULL,
    calculation_type character varying(20) NOT NULL,
    calculation_value numeric(12,2) NOT NULL,
    calculated_amount numeric(12,2) NOT NULL,
    currency character varying(10) DEFAULT 'INR'::character varying,
    fee_status character varying(30) DEFAULT 'Pending'::character varying,
    remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- Name: accommodation_booking_fee_fee_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_booking_fee ALTER COLUMN fee_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_booking_fee_fee_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_booking_payment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_booking_payment (
    payment_id bigint NOT NULL,
    booking_id bigint NOT NULL,
    payment_type character varying(30),
    payment_date timestamp without time zone,
    amount numeric(12,2) NOT NULL,
    currency character varying(10) DEFAULT 'INR'::character varying,
    payment_method character varying(50),
    payment_status character varying(30) DEFAULT 'Pending'::character varying,
    transaction_reference character varying(150),
    received_by character varying(150),
    verified_by character varying(150),
    verified_at timestamp without time zone,
    remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    central_payment_id bigint
);


--
-- Name: accommodation_booking_payment_payment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_booking_payment ALTER COLUMN payment_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_booking_payment_payment_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_booking_request; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_booking_request (
    request_id bigint NOT NULL,
    booking_id bigint,
    customer_id bigint,
    property_id bigint NOT NULL,
    room_type_id bigint,
    unit_id bigint,
    requested_check_in date NOT NULL,
    requested_check_out date NOT NULL,
    requested_rooms integer DEFAULT 1,
    number_of_adults integer DEFAULT 1,
    number_of_children integer DEFAULT 0,
    customer_name character varying(150) NOT NULL,
    customer_mobile character varying(30) NOT NULL,
    customer_email character varying(200),
    request_status character varying(50) DEFAULT 'Submitted'::character varying,
    special_requests text,
    staff_remarks text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone,
    CONSTRAINT chk_accommodation_request_dates CHECK ((requested_check_out > requested_check_in))
);


--
-- Name: accommodation_booking_request_request_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_booking_request ALTER COLUMN request_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.accommodation_booking_request_request_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_booking_status_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_booking_status_history (
    history_id bigint NOT NULL,
    booking_id bigint NOT NULL,
    previous_status character varying(30),
    new_status character varying(30) NOT NULL,
    changed_by character varying(150),
    change_reason text,
    changed_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    remarks text
);


--
-- Name: accommodation_booking_status_history_history_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_booking_status_history ALTER COLUMN history_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_booking_status_history_history_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_cancellation_policy; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_cancellation_policy (
    policy_id bigint NOT NULL,
    property_id bigint NOT NULL,
    policy_name character varying(150) NOT NULL,
    description text,
    cancellation_deadline_hours integer,
    refund_percentage numeric(5,2),
    penalty_amount numeric(12,2),
    is_active boolean DEFAULT true,
    remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone
);


--
-- Name: accommodation_cancellation_policy_assignment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_cancellation_policy_assignment (
    assignment_id bigint CONSTRAINT accommodation_cancellation_policy_assign_assignment_id_not_null NOT NULL,
    policy_id bigint NOT NULL,
    property_id bigint CONSTRAINT accommodation_cancellation_policy_assignme_property_id_not_null NOT NULL,
    room_type_id bigint,
    pricing_id bigint,
    effective_from date,
    effective_to date,
    is_active boolean DEFAULT true,
    remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- Name: accommodation_cancellation_policy_assignment_assignment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_cancellation_policy_assignment ALTER COLUMN assignment_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_cancellation_policy_assignment_assignment_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_cancellation_policy_policy_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_cancellation_policy ALTER COLUMN policy_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_cancellation_policy_policy_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_guest; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_guest (
    guest_id bigint NOT NULL,
    guest_name character varying(200) NOT NULL,
    mobile_number character varying(20) NOT NULL,
    alternate_mobile character varying(20),
    email character varying(200),
    address text,
    city character varying(100),
    state character varying(100),
    country character varying(100) DEFAULT 'India'::character varying,
    id_proof_type character varying(50),
    id_proof_number character varying(100),
    remarks text,
    is_active boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone,
    customer_id bigint
);


--
-- Name: accommodation_guest_guest_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_guest ALTER COLUMN guest_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_guest_guest_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_pricing; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_pricing (
    pricing_id bigint NOT NULL,
    property_id bigint NOT NULL,
    room_type_id bigint NOT NULL,
    price_name character varying(150),
    price_type character varying(30) DEFAULT 'Standard'::character varying,
    start_date date,
    end_date date,
    day_of_week integer,
    base_price numeric(12,2) NOT NULL,
    extra_adult_price numeric(12,2) DEFAULT 0,
    extra_child_price numeric(12,2) DEFAULT 0,
    currency character varying(10) DEFAULT 'INR'::character varying,
    minimum_nights integer DEFAULT 1,
    is_active boolean DEFAULT true,
    remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone,
    unit_id bigint,
    priority integer DEFAULT 0,
    CONSTRAINT chk_accommodation_pricing_amount CHECK ((base_price >= (0)::numeric))
);


--
-- Name: accommodation_pricing_pricing_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_pricing ALTER COLUMN pricing_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_pricing_pricing_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_property; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_property (
    property_id bigint NOT NULL,
    property_name character varying(200) NOT NULL,
    property_type character varying(50),
    address text,
    locality character varying(150),
    city character varying(100),
    district character varying(100),
    state character varying(100) DEFAULT 'Kerala'::character varying,
    pincode character varying(10),
    contact_name character varying(150),
    contact_mobile character varying(20),
    is_active boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone,
    vendor_id bigint
);


--
-- Name: accommodation_property_amenity; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_property_amenity (
    property_amenity_id bigint NOT NULL,
    property_id bigint NOT NULL,
    amenity_id bigint NOT NULL,
    is_available boolean DEFAULT true,
    is_chargeable boolean DEFAULT false,
    additional_charge numeric(12,2) DEFAULT 0,
    remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- Name: accommodation_property_amenity_property_amenity_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_property_amenity ALTER COLUMN property_amenity_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_property_amenity_property_amenity_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_property_image; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_property_image (
    image_id bigint NOT NULL,
    property_id bigint NOT NULL,
    image_url text NOT NULL,
    image_title character varying(200),
    image_description text,
    is_cover_image boolean DEFAULT false,
    display_order integer DEFAULT 0,
    is_active boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone
);


--
-- Name: accommodation_property_image_image_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_property_image ALTER COLUMN image_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_property_image_image_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_property_property_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_property ALTER COLUMN property_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_property_property_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_provider_contact; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_provider_contact (
    contact_id bigint NOT NULL,
    property_id bigint NOT NULL,
    contact_name character varying(150) NOT NULL,
    designation character varying(100),
    mobile_number character varying(30),
    alternate_mobile character varying(30),
    email character varying(200),
    preferred_contact_method character varying(50),
    is_primary boolean DEFAULT false,
    is_active boolean DEFAULT true,
    remarks text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone
);


--
-- Name: accommodation_provider_contact_contact_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_provider_contact ALTER COLUMN contact_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.accommodation_provider_contact_contact_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_room_amenity; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_room_amenity (
    room_amenity_id bigint NOT NULL,
    room_type_id bigint,
    unit_id bigint,
    amenity_id bigint NOT NULL,
    is_available boolean DEFAULT true,
    is_chargeable boolean DEFAULT false,
    additional_charge numeric(12,2) DEFAULT 0,
    remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- Name: accommodation_room_amenity_room_amenity_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_room_amenity ALTER COLUMN room_amenity_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_room_amenity_room_amenity_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_room_availability; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_room_availability (
    availability_id bigint NOT NULL,
    property_id bigint NOT NULL,
    room_type_id bigint NOT NULL,
    availability_date date NOT NULL,
    total_rooms integer DEFAULT 0 NOT NULL,
    available_rooms integer DEFAULT 0 NOT NULL,
    blocked_rooms integer DEFAULT 0 NOT NULL,
    is_available boolean DEFAULT true,
    last_verified_at timestamp without time zone,
    verified_by character varying(150),
    remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone,
    CONSTRAINT chk_accommodation_inventory CHECK (((available_rooms >= 0) AND (blocked_rooms >= 0) AND (total_rooms >= 0) AND ((available_rooms + blocked_rooms) <= total_rooms))),
    CONSTRAINT chk_availability_available_rooms CHECK ((available_rooms >= 0)),
    CONSTRAINT chk_availability_blocked_rooms CHECK ((blocked_rooms >= 0)),
    CONSTRAINT chk_availability_room_balance CHECK (((available_rooms + blocked_rooms) <= total_rooms)),
    CONSTRAINT chk_availability_total_rooms CHECK ((total_rooms >= 0)),
    CONSTRAINT chk_available_rooms CHECK ((available_rooms >= 0)),
    CONSTRAINT chk_total_rooms CHECK ((total_rooms >= 0))
);


--
-- Name: accommodation_room_availability_availability_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_room_availability ALTER COLUMN availability_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_room_availability_availability_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_room_image; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_room_image (
    image_id bigint NOT NULL,
    room_type_id bigint,
    unit_id bigint,
    image_url text NOT NULL,
    image_title character varying(200),
    image_description text,
    is_primary boolean DEFAULT false,
    display_order integer DEFAULT 0,
    is_active boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone,
    CONSTRAINT chk_room_image_owner CHECK ((((room_type_id IS NOT NULL) AND (unit_id IS NULL)) OR ((room_type_id IS NULL) AND (unit_id IS NOT NULL))))
);


--
-- Name: accommodation_room_image_image_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_room_image ALTER COLUMN image_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_room_image_image_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_room_type; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_room_type (
    room_type_id bigint NOT NULL,
    property_id bigint NOT NULL,
    room_type_name character varying(150) NOT NULL,
    description text,
    total_rooms integer DEFAULT 0,
    max_adults integer DEFAULT 2,
    max_children integer DEFAULT 0,
    max_occupancy integer,
    bed_type character varying(100),
    room_size_sqft numeric(10,2),
    has_ac boolean DEFAULT false,
    base_price numeric(12,2),
    extra_adult_price numeric(12,2),
    extra_child_price numeric(12,2),
    is_active boolean DEFAULT true,
    remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone
);


--
-- Name: accommodation_room_type_room_type_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_room_type ALTER COLUMN room_type_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_room_type_room_type_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_unit; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_unit (
    unit_id bigint NOT NULL,
    property_id bigint NOT NULL,
    unit_name character varying(150) NOT NULL,
    unit_type character varying(50),
    unit_number character varying(50),
    floor_number character varying(20),
    max_adults integer DEFAULT 2,
    max_children integer DEFAULT 0,
    max_occupancy integer,
    number_of_bedrooms integer DEFAULT 1,
    number_of_bathrooms integer DEFAULT 1,
    has_ac boolean DEFAULT false,
    is_active boolean DEFAULT true,
    remarks text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone,
    room_type_id bigint
);


--
-- Name: accommodation_unit_availability; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accommodation_unit_availability (
    unit_availability_id bigint NOT NULL,
    property_id bigint NOT NULL,
    unit_id bigint NOT NULL,
    availability_date date NOT NULL,
    availability_status character varying(50) DEFAULT 'Available'::character varying,
    last_verified_at timestamp with time zone,
    verified_by character varying(150),
    remarks text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone,
    CONSTRAINT chk_unit_availability_status CHECK (((availability_status)::text = ANY ((ARRAY['Available'::character varying, 'Held'::character varying, 'Booked'::character varying, 'Blocked'::character varying, 'Unavailable'::character varying])::text[])))
);


--
-- Name: accommodation_unit_availability_unit_availability_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_unit_availability ALTER COLUMN unit_availability_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.accommodation_unit_availability_unit_availability_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_unit_unit_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.accommodation_unit ALTER COLUMN unit_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.accommodation_unit_unit_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: activity_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.activity_logs (
    id bigint NOT NULL,
    user_id bigint,
    activity_type character varying(100),
    details jsonb,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: activity_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.activity_logs ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.activity_logs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: audit_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.audit_logs (
    id bigint NOT NULL,
    actor_user_id bigint,
    entity_type character varying(100),
    entity_id bigint,
    action character varying(60),
    old_values jsonb,
    new_values jsonb,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: audit_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.audit_logs ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.audit_logs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: booking_assignments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.booking_assignments (
    id bigint NOT NULL,
    booking_id bigint,
    vendor_id bigint,
    staff_user_id bigint,
    status character varying(40),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: booking_assignments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.booking_assignments ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.booking_assignments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: booking_cancellations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.booking_cancellations (
    id bigint NOT NULL,
    booking_id bigint,
    reason text,
    cancelled_by bigint,
    cancelled_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: booking_cancellations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.booking_cancellations ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.booking_cancellations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: booking_confirmations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.booking_confirmations (
    id bigint NOT NULL,
    booking_id bigint,
    confirmed_by bigint,
    confirmation_code character varying(100),
    confirmed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: booking_confirmations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.booking_confirmations ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.booking_confirmations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: booking_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.booking_items (
    id bigint NOT NULL,
    booking_id bigint,
    service_id bigint,
    event_id bigint,
    item_type character varying(60),
    quantity numeric(12,2),
    unit_price numeric(18,2),
    line_total numeric(18,2),
    details jsonb,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_booking_items_price CHECK ((unit_price >= (0)::numeric)),
    CONSTRAINT chk_booking_items_quantity CHECK ((quantity > (0)::numeric))
);


--
-- Name: booking_items_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.booking_items ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.booking_items_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: booking_notes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.booking_notes (
    id bigint NOT NULL,
    booking_id bigint,
    note text,
    author_user_id bigint,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: booking_notes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.booking_notes ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.booking_notes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: booking_participants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.booking_participants (
    id bigint NOT NULL,
    booking_id bigint,
    customer_id bigint,
    participant_name character varying(160),
    participant_role character varying(50),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: booking_participants_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.booking_participants ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.booking_participants_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: booking_requests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.booking_requests (
    id bigint NOT NULL,
    booking_id bigint,
    customer_id bigint,
    request_text text,
    status character varying(40),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: booking_requests_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.booking_requests ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.booking_requests_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: booking_status_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.booking_status_history (
    id bigint NOT NULL,
    booking_id bigint,
    old_status character varying(40),
    new_status character varying(40),
    changed_by bigint,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: booking_status_history_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.booking_status_history ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.booking_status_history_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: bookings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bookings (
    id bigint NOT NULL,
    booking_reference character varying(70),
    customer_id bigint,
    status character varying(40),
    total_amount numeric(18,2),
    currency_code character varying(3),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_bookings_total_amount CHECK ((total_amount >= (0)::numeric))
);


--
-- Name: bookings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.bookings ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.bookings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: communication_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.communication_logs (
    id bigint NOT NULL,
    customer_id bigint,
    booking_id bigint,
    channel character varying(30),
    direction character varying(20),
    summary text,
    occurred_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: communication_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.communication_logs ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.communication_logs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: countries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.countries (
    id bigint NOT NULL,
    iso_code character varying(3),
    country_name character varying(120),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: countries_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.countries ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.countries_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: currencies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.currencies (
    id bigint NOT NULL,
    currency_code character varying(3),
    currency_name character varying(100),
    symbol character varying(10),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: currencies_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.currencies ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.currencies_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: customer_addresses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.customer_addresses (
    id bigint NOT NULL,
    customer_id bigint NOT NULL,
    address_type character varying(50),
    address_line text,
    locality character varying(120),
    city character varying(120),
    state character varying(120),
    pincode character varying(12),
    country character varying(100),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: customer_addresses_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.customer_addresses ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.customer_addresses_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: customer_contacts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.customer_contacts (
    id bigint NOT NULL,
    customer_id bigint NOT NULL,
    contact_type character varying(40),
    contact_value character varying(254),
    is_primary boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: customer_contacts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.customer_contacts ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.customer_contacts_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: customer_enquiries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.customer_enquiries (
    id bigint NOT NULL,
    customer_id bigint,
    subject character varying(200),
    enquiry_text text,
    status character varying(30),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: customer_enquiries_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.customer_enquiries ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.customer_enquiries_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: customer_notes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.customer_notes (
    id bigint NOT NULL,
    customer_id bigint NOT NULL,
    note text,
    author_user_id bigint,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: customer_notes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.customer_notes ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.customer_notes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: customer_preferences; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.customer_preferences (
    id bigint NOT NULL,
    customer_id bigint NOT NULL,
    preference_key character varying(100),
    preference_value text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: customer_preferences_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.customer_preferences ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.customer_preferences_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: customer_service_fees; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.customer_service_fees (
    id bigint NOT NULL,
    booking_id bigint,
    fee_name character varying(120),
    amount numeric(18,2),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_customer_service_fees_amount CHECK ((amount >= (0)::numeric))
);


--
-- Name: customer_service_fees_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.customer_service_fees ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.customer_service_fees_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: customers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.customers (
    id bigint NOT NULL,
    user_id bigint,
    full_name character varying(180) NOT NULL,
    mobile character varying(30),
    email character varying(254),
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: customers_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.customers ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.customers_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: districts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.districts (
    id bigint NOT NULL,
    state_id bigint,
    district_name character varying(120),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: districts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.districts ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.districts_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: document_links; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.document_links (
    id bigint NOT NULL,
    document_id bigint,
    entity_type character varying(100),
    entity_id bigint,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: document_links_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.document_links ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.document_links_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: document_types; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.document_types (
    id bigint NOT NULL,
    type_code character varying(100),
    description text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: document_types_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.document_types ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.document_types_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: documents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.documents (
    id bigint NOT NULL,
    document_type_id bigint,
    file_name character varying(250),
    storage_key text,
    content_type character varying(120),
    uploaded_by bigint,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: documents_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.documents ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.documents_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_categories; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_categories (
    id bigint NOT NULL,
    category_name character varying(120) NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_categories_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_categories ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_categories_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_documents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_documents (
    id bigint NOT NULL,
    event_id bigint,
    document_name character varying(200),
    storage_key text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_documents_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_documents ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_documents_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_guest_groups; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_guest_groups (
    id bigint NOT NULL,
    event_id bigint,
    group_name character varying(120),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_guest_groups_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_guest_groups ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_guest_groups_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_guests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_guests (
    id bigint NOT NULL,
    event_id bigint,
    group_id bigint,
    guest_name character varying(160),
    contact character varying(40),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_guests_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_guests ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_guests_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_programmes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_programmes (
    id bigint NOT NULL,
    event_id bigint,
    programme_name character varying(180),
    starts_at timestamp with time zone,
    ends_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_programmes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_programmes ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_programmes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_requirements; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_requirements (
    id bigint NOT NULL,
    event_id bigint,
    requirement_text text,
    priority character varying(30),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_requirements_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_requirements ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_requirements_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_schedules; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_schedules (
    id bigint NOT NULL,
    event_id bigint,
    venue_space_id bigint,
    starts_at timestamp with time zone,
    ends_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_event_schedules_dates CHECK ((ends_at > starts_at))
);


--
-- Name: event_schedules_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_schedules ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_schedules_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_service_assignments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_service_assignments (
    id bigint NOT NULL,
    event_id bigint,
    service_id bigint,
    quantity numeric(12,2),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_service_assignments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_service_assignments ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_service_assignments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_status_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_status_history (
    id bigint NOT NULL,
    event_id bigint,
    previous_status character varying(40),
    new_status character varying(40),
    changed_by bigint,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_status_history_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_status_history ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_status_history_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_types; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_types (
    id bigint NOT NULL,
    type_name character varying(120) NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_types_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_types ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_types_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_vendor_assignments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_vendor_assignments (
    id bigint NOT NULL,
    event_id bigint,
    vendor_id bigint,
    service_id bigint,
    status character varying(30),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_vendor_assignments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_vendor_assignments ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_vendor_assignments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_venue_spaces; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_venue_spaces (
    id bigint NOT NULL,
    venue_id bigint,
    space_name character varying(150),
    capacity integer,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_venue_spaces_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_venue_spaces ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_venue_spaces_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_venues; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_venues (
    id bigint NOT NULL,
    vendor_id bigint,
    venue_name character varying(180),
    address text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: event_venues_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_venues ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.event_venues_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.events (
    id bigint NOT NULL,
    customer_id bigint,
    event_type_id bigint,
    category_id bigint,
    event_name character varying(200),
    status character varying(40),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.events ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: financial_adjustments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.financial_adjustments (
    id bigint NOT NULL,
    transaction_id bigint,
    booking_id bigint,
    amount numeric(18,2),
    reason text,
    approved_by bigint,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: financial_adjustments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.financial_adjustments ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.financial_adjustments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: financial_transactions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.financial_transactions (
    id bigint NOT NULL,
    booking_id bigint,
    payment_id bigint,
    transaction_type character varying(50),
    amount numeric(18,2),
    currency_code character varying(3),
    occurred_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: financial_transactions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.financial_transactions ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.financial_transactions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_login_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_login_history (
    id bigint NOT NULL,
    user_id bigint,
    succeeded boolean,
    ip_address inet,
    occurred_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_login_history_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_login_history ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_login_history_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_permissions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_permissions (
    id bigint NOT NULL,
    permission_code character varying(150) NOT NULL,
    description text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_permissions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_permissions ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_permissions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_role_claims; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_role_claims (
    id bigint NOT NULL,
    role_id bigint NOT NULL,
    claim_type character varying(150),
    claim_value text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_role_claims_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_role_claims ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_role_claims_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_role_permissions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_role_permissions (
    id bigint NOT NULL,
    role_id bigint NOT NULL,
    permission_id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_role_permissions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_role_permissions ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_role_permissions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_roles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_roles (
    id bigint NOT NULL,
    role_name character varying(100) NOT NULL,
    description text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_roles_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_roles ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_roles_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_security_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_security_events (
    id bigint NOT NULL,
    user_id bigint,
    event_type character varying(100),
    details jsonb,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_security_events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_security_events ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_security_events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_user_claims; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_user_claims (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    claim_type character varying(150),
    claim_value text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_user_claims_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_user_claims ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_user_claims_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_user_logins; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_user_logins (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    provider character varying(100),
    provider_key character varying(250),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_user_logins_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_user_logins ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_user_logins_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_user_roles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_user_roles (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    role_id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_user_roles_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_user_roles ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_user_roles_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_user_sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_user_sessions (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    session_hash text,
    expires_at timestamp with time zone,
    revoked_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_user_sessions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_user_sessions ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_user_sessions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_user_tokens; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_user_tokens (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    provider character varying(100),
    token_name character varying(100),
    token_value text,
    expires_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_user_tokens_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_user_tokens ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_user_tokens_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: identity_users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identity_users (
    id bigint NOT NULL,
    email character varying(254),
    password_hash text,
    display_name character varying(160),
    phone character varying(30),
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: identity_users_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.identity_users ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.identity_users_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: invoice_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.invoice_items (
    id bigint NOT NULL,
    invoice_id bigint,
    description text,
    quantity numeric(12,2),
    unit_price numeric(18,2),
    amount numeric(18,2),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_invoice_items_amount CHECK ((amount >= (0)::numeric))
);


--
-- Name: invoice_items_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.invoice_items ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.invoice_items_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: invoices; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.invoices (
    id bigint NOT NULL,
    booking_id bigint,
    customer_id bigint,
    invoice_number character varying(80),
    issued_on date,
    status character varying(40),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: invoices_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.invoices ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.invoices_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: locations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.locations (
    id bigint NOT NULL,
    district_id bigint,
    location_name character varying(150),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: locations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.locations ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.locations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: notification_delivery_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notification_delivery_history (
    id bigint NOT NULL,
    recipient_id bigint,
    delivery_status character varying(40),
    provider_reference character varying(200),
    attempted_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: notification_delivery_history_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.notification_delivery_history ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.notification_delivery_history_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: notification_preferences; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notification_preferences (
    id bigint NOT NULL,
    customer_id bigint,
    channel character varying(30),
    is_enabled boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: notification_preferences_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.notification_preferences ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.notification_preferences_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: notification_recipients; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notification_recipients (
    id bigint NOT NULL,
    notification_id bigint,
    customer_id bigint,
    destination character varying(254),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: notification_recipients_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.notification_recipients ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.notification_recipients_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: notification_templates; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notification_templates (
    id bigint NOT NULL,
    template_code character varying(120),
    channel character varying(30),
    subject character varying(200),
    body text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: notification_templates_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.notification_templates ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.notification_templates_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: notifications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notifications (
    id bigint NOT NULL,
    template_id bigint,
    channel character varying(30),
    status character varying(30),
    scheduled_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: notifications_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.notifications ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.notifications_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: payment_allocations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payment_allocations (
    id bigint NOT NULL,
    payment_id bigint,
    booking_item_id bigint,
    booking_id bigint,
    allocated_amount numeric(18,2),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_payment_allocations_amount CHECK ((allocated_amount > (0)::numeric))
);


--
-- Name: payment_allocations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.payment_allocations ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.payment_allocations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: payment_methods; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payment_methods (
    id bigint NOT NULL,
    method_code character varying(50),
    method_name character varying(100),
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: payment_methods_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.payment_methods ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.payment_methods_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: payment_records; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payment_records (
    id bigint NOT NULL,
    customer_id bigint,
    booking_id bigint,
    payment_method_id bigint,
    amount numeric(18,2),
    currency_code character varying(3),
    status character varying(40),
    external_reference character varying(200),
    paid_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_payment_records_amount CHECK ((amount >= (0)::numeric))
);


--
-- Name: payment_records_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.payment_records ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.payment_records_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: refunds; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.refunds (
    id bigint NOT NULL,
    payment_id bigint,
    amount numeric(18,2),
    status character varying(40),
    reason text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_refunds_amount CHECK ((amount > (0)::numeric))
);


--
-- Name: refunds_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.refunds ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.refunds_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: review_moderation_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.review_moderation_history (
    id bigint NOT NULL,
    review_id bigint,
    action character varying(40),
    moderator_user_id bigint,
    reason text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: review_moderation_history_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.review_moderation_history ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.review_moderation_history_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: review_ratings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.review_ratings (
    id bigint NOT NULL,
    review_id bigint,
    criterion character varying(100),
    rating smallint,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_review_ratings_rating CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- Name: review_ratings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.review_ratings ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.review_ratings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: review_responses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.review_responses (
    id bigint NOT NULL,
    review_id bigint,
    vendor_id bigint,
    responder_user_id bigint,
    response_text text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: review_responses_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.review_responses ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.review_responses_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: reviews; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.reviews (
    id bigint NOT NULL,
    customer_id bigint,
    booking_item_id bigint,
    vendor_id bigint,
    rating smallint,
    review_text text,
    status character varying(30),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_reviews_rating CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- Name: reviews_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.reviews ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.reviews_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: scheduled_jobs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.scheduled_jobs (
    id bigint NOT NULL,
    job_code character varying(150),
    cron_expression character varying(100),
    next_run_at timestamp with time zone,
    is_enabled boolean DEFAULT true,
    last_status character varying(40),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: scheduled_jobs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.scheduled_jobs ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.scheduled_jobs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: service_availability; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.service_availability (
    id bigint NOT NULL,
    service_id bigint,
    availability_date date,
    capacity integer,
    status character varying(30),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_service_availability_capacity CHECK ((capacity >= 0))
);


--
-- Name: service_availability_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.service_availability ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.service_availability_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: service_categories; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.service_categories (
    id bigint NOT NULL,
    category_name character varying(150) NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: service_categories_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.service_categories ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.service_categories_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: service_media; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.service_media (
    id bigint NOT NULL,
    service_id bigint,
    media_url text,
    media_type character varying(40),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: service_media_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.service_media ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.service_media_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: service_package_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.service_package_items (
    id bigint NOT NULL,
    package_id bigint,
    service_id bigint,
    variant_id bigint,
    quantity numeric(12,2),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: service_package_items_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.service_package_items ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.service_package_items_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: service_packages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.service_packages (
    id bigint NOT NULL,
    package_name character varying(180),
    description text,
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: service_packages_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.service_packages ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.service_packages_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: service_pricing; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.service_pricing (
    id bigint NOT NULL,
    service_id bigint,
    variant_id bigint,
    amount numeric(18,2),
    currency_code character varying(3),
    valid_from date,
    valid_to date,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_service_pricing_amount CHECK ((amount >= (0)::numeric))
);


--
-- Name: service_pricing_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.service_pricing ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.service_pricing_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: service_variants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.service_variants (
    id bigint NOT NULL,
    service_id bigint,
    variant_name character varying(150),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: service_variants_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.service_variants ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.service_variants_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: services; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.services (
    id bigint NOT NULL,
    category_id bigint,
    service_name character varying(180),
    description text,
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: services_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.services ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.services_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: states; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.states (
    id bigint NOT NULL,
    country_id bigint,
    state_name character varying(120),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: states_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.states ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.states_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: system_error_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.system_error_logs (
    id bigint NOT NULL,
    error_code character varying(100),
    message text,
    stack_trace text,
    context jsonb,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: system_error_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.system_error_logs ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.system_error_logs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: system_features; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.system_features (
    id bigint NOT NULL,
    module_id bigint,
    feature_code character varying(120),
    is_enabled boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: system_features_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.system_features ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.system_features_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: system_modules; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.system_modules (
    id bigint NOT NULL,
    module_code character varying(100),
    is_enabled boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: system_modules_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.system_modules ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.system_modules_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: system_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.system_settings (
    id bigint NOT NULL,
    setting_key character varying(160),
    setting_value jsonb,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: system_settings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.system_settings ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.system_settings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_addresses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_addresses (
    id bigint NOT NULL,
    vendor_id bigint NOT NULL,
    address_line text,
    city character varying(120),
    district character varying(120),
    state character varying(120),
    pincode character varying(12),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendor_addresses_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_addresses ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_addresses_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_availability; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_availability (
    id bigint NOT NULL,
    vendor_id bigint NOT NULL,
    availability_date date,
    status character varying(30),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendor_availability_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_availability ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_availability_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_bank_accounts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_bank_accounts (
    id bigint NOT NULL,
    vendor_id bigint NOT NULL,
    account_holder character varying(180),
    bank_name character varying(180),
    account_reference_encrypted text,
    ifsc character varying(20),
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendor_bank_accounts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_bank_accounts ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_bank_accounts_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_categories; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_categories (
    id bigint NOT NULL,
    category_name character varying(120) NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendor_categories_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_categories ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_categories_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_category_assignments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_category_assignments (
    id bigint NOT NULL,
    vendor_id bigint NOT NULL,
    category_id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendor_category_assignments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_category_assignments ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_category_assignments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_commissions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_commissions (
    id bigint NOT NULL,
    vendor_id bigint,
    booking_item_id bigint,
    commission_amount numeric(18,2),
    status character varying(40),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_vendor_commissions_amount CHECK ((commission_amount >= (0)::numeric))
);


--
-- Name: vendor_commissions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_commissions ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_commissions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_contacts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_contacts (
    id bigint NOT NULL,
    vendor_id bigint NOT NULL,
    contact_name character varying(160),
    mobile character varying(30),
    email character varying(254),
    is_primary boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendor_contacts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_contacts ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_contacts_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_documents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_documents (
    id bigint NOT NULL,
    vendor_id bigint NOT NULL,
    document_type character varying(100),
    storage_key text,
    verification_status character varying(30),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendor_documents_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_documents ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_documents_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_service_areas; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_service_areas (
    id bigint NOT NULL,
    vendor_id bigint NOT NULL,
    area_name character varying(150),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendor_service_areas_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_service_areas ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_service_areas_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_service_offerings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_service_offerings (
    id bigint NOT NULL,
    vendor_id bigint,
    service_id bigint,
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendor_service_offerings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_service_offerings ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_service_offerings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_settlements; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_settlements (
    id bigint NOT NULL,
    vendor_id bigint,
    amount numeric(18,2),
    currency_code character varying(3),
    status character varying(40),
    settled_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone,
    CONSTRAINT chk_vendor_settlements_amount CHECK ((amount >= (0)::numeric))
);


--
-- Name: vendor_settlements_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_settlements ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_settlements_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_status_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_status_history (
    id bigint NOT NULL,
    vendor_id bigint NOT NULL,
    previous_status character varying(40),
    new_status character varying(40),
    changed_by bigint,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendor_status_history_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_status_history ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_status_history_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendor_verification; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendor_verification (
    id bigint NOT NULL,
    vendor_id bigint NOT NULL,
    reviewed_by bigint,
    decision character varying(30),
    remarks text,
    reviewed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendor_verification_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendor_verification ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendor_verification_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vendors; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vendors (
    id bigint NOT NULL,
    vendor_name character varying(200) NOT NULL,
    owner_user_id bigint,
    registration_status character varying(40),
    is_active boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone
);


--
-- Name: vendors_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vendors ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vendors_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: accommodation_amenity accommodation_amenity_amenity_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_amenity
    ADD CONSTRAINT accommodation_amenity_amenity_name_key UNIQUE (amenity_name);


--
-- Name: accommodation_amenity accommodation_amenity_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_amenity
    ADD CONSTRAINT accommodation_amenity_pkey PRIMARY KEY (amenity_id);


--
-- Name: accommodation_availability_verification accommodation_availability_verification_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_availability_verification
    ADD CONSTRAINT accommodation_availability_verification_pkey PRIMARY KEY (verification_id);


--
-- Name: accommodation_booking_allocation accommodation_booking_allocation_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_allocation
    ADD CONSTRAINT accommodation_booking_allocation_pkey PRIMARY KEY (allocation_id);


--
-- Name: accommodation_booking accommodation_booking_booking_reference_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking
    ADD CONSTRAINT accommodation_booking_booking_reference_key UNIQUE (booking_reference);


--
-- Name: accommodation_booking_coordination accommodation_booking_coordination_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_coordination
    ADD CONSTRAINT accommodation_booking_coordination_pkey PRIMARY KEY (coordination_id);


--
-- Name: accommodation_booking_fee accommodation_booking_fee_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_fee
    ADD CONSTRAINT accommodation_booking_fee_pkey PRIMARY KEY (fee_id);


--
-- Name: accommodation_booking_payment accommodation_booking_payment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_payment
    ADD CONSTRAINT accommodation_booking_payment_pkey PRIMARY KEY (payment_id);


--
-- Name: accommodation_booking accommodation_booking_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking
    ADD CONSTRAINT accommodation_booking_pkey PRIMARY KEY (booking_id);


--
-- Name: accommodation_booking_request accommodation_booking_request_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_request
    ADD CONSTRAINT accommodation_booking_request_pkey PRIMARY KEY (request_id);


--
-- Name: accommodation_booking_status_history accommodation_booking_status_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_status_history
    ADD CONSTRAINT accommodation_booking_status_history_pkey PRIMARY KEY (history_id);


--
-- Name: accommodation_cancellation_policy_assignment accommodation_cancellation_policy_assignment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_cancellation_policy_assignment
    ADD CONSTRAINT accommodation_cancellation_policy_assignment_pkey PRIMARY KEY (assignment_id);


--
-- Name: accommodation_cancellation_policy accommodation_cancellation_policy_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_cancellation_policy
    ADD CONSTRAINT accommodation_cancellation_policy_pkey PRIMARY KEY (policy_id);


--
-- Name: accommodation_guest accommodation_guest_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_guest
    ADD CONSTRAINT accommodation_guest_pkey PRIMARY KEY (guest_id);


--
-- Name: accommodation_pricing accommodation_pricing_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_pricing
    ADD CONSTRAINT accommodation_pricing_pkey PRIMARY KEY (pricing_id);


--
-- Name: accommodation_property_amenity accommodation_property_amenity_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_property_amenity
    ADD CONSTRAINT accommodation_property_amenity_pkey PRIMARY KEY (property_amenity_id);


--
-- Name: accommodation_property_amenity accommodation_property_amenity_property_id_amenity_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_property_amenity
    ADD CONSTRAINT accommodation_property_amenity_property_id_amenity_id_key UNIQUE (property_id, amenity_id);


--
-- Name: accommodation_property_image accommodation_property_image_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_property_image
    ADD CONSTRAINT accommodation_property_image_pkey PRIMARY KEY (image_id);


--
-- Name: accommodation_property accommodation_property_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_property
    ADD CONSTRAINT accommodation_property_pkey PRIMARY KEY (property_id);


--
-- Name: accommodation_provider_contact accommodation_provider_contact_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_provider_contact
    ADD CONSTRAINT accommodation_provider_contact_pkey PRIMARY KEY (contact_id);


--
-- Name: accommodation_room_amenity accommodation_room_amenity_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_amenity
    ADD CONSTRAINT accommodation_room_amenity_pkey PRIMARY KEY (room_amenity_id);


--
-- Name: accommodation_room_availability accommodation_room_availability_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_availability
    ADD CONSTRAINT accommodation_room_availability_pkey PRIMARY KEY (availability_id);


--
-- Name: accommodation_room_image accommodation_room_image_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_image
    ADD CONSTRAINT accommodation_room_image_pkey PRIMARY KEY (image_id);


--
-- Name: accommodation_room_type accommodation_room_type_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_type
    ADD CONSTRAINT accommodation_room_type_pkey PRIMARY KEY (room_type_id);


--
-- Name: accommodation_unit_availability accommodation_unit_availability_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_unit_availability
    ADD CONSTRAINT accommodation_unit_availability_pkey PRIMARY KEY (unit_availability_id);


--
-- Name: accommodation_unit accommodation_unit_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_unit
    ADD CONSTRAINT accommodation_unit_pkey PRIMARY KEY (unit_id);


--
-- Name: activity_logs activity_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.activity_logs
    ADD CONSTRAINT activity_logs_pkey PRIMARY KEY (id);


--
-- Name: audit_logs audit_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_pkey PRIMARY KEY (id);


--
-- Name: booking_assignments booking_assignments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_assignments
    ADD CONSTRAINT booking_assignments_pkey PRIMARY KEY (id);


--
-- Name: booking_cancellations booking_cancellations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_cancellations
    ADD CONSTRAINT booking_cancellations_pkey PRIMARY KEY (id);


--
-- Name: booking_confirmations booking_confirmations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_confirmations
    ADD CONSTRAINT booking_confirmations_pkey PRIMARY KEY (id);


--
-- Name: booking_items booking_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_items
    ADD CONSTRAINT booking_items_pkey PRIMARY KEY (id);


--
-- Name: booking_notes booking_notes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_notes
    ADD CONSTRAINT booking_notes_pkey PRIMARY KEY (id);


--
-- Name: booking_participants booking_participants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_participants
    ADD CONSTRAINT booking_participants_pkey PRIMARY KEY (id);


--
-- Name: booking_requests booking_requests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_requests
    ADD CONSTRAINT booking_requests_pkey PRIMARY KEY (id);


--
-- Name: booking_status_history booking_status_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_status_history
    ADD CONSTRAINT booking_status_history_pkey PRIMARY KEY (id);


--
-- Name: bookings bookings_booking_reference_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT bookings_booking_reference_key UNIQUE (booking_reference);


--
-- Name: bookings bookings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT bookings_pkey PRIMARY KEY (id);


--
-- Name: communication_logs communication_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.communication_logs
    ADD CONSTRAINT communication_logs_pkey PRIMARY KEY (id);


--
-- Name: countries countries_iso_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.countries
    ADD CONSTRAINT countries_iso_code_key UNIQUE (iso_code);


--
-- Name: countries countries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.countries
    ADD CONSTRAINT countries_pkey PRIMARY KEY (id);


--
-- Name: currencies currencies_currency_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.currencies
    ADD CONSTRAINT currencies_currency_code_key UNIQUE (currency_code);


--
-- Name: currencies currencies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.currencies
    ADD CONSTRAINT currencies_pkey PRIMARY KEY (id);


--
-- Name: customer_addresses customer_addresses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_addresses
    ADD CONSTRAINT customer_addresses_pkey PRIMARY KEY (id);


--
-- Name: customer_contacts customer_contacts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_contacts
    ADD CONSTRAINT customer_contacts_pkey PRIMARY KEY (id);


--
-- Name: customer_enquiries customer_enquiries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_enquiries
    ADD CONSTRAINT customer_enquiries_pkey PRIMARY KEY (id);


--
-- Name: customer_notes customer_notes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_notes
    ADD CONSTRAINT customer_notes_pkey PRIMARY KEY (id);


--
-- Name: customer_preferences customer_preferences_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_preferences
    ADD CONSTRAINT customer_preferences_pkey PRIMARY KEY (id);


--
-- Name: customer_service_fees customer_service_fees_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_service_fees
    ADD CONSTRAINT customer_service_fees_pkey PRIMARY KEY (id);


--
-- Name: customers customers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customers
    ADD CONSTRAINT customers_pkey PRIMARY KEY (id);


--
-- Name: districts districts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.districts
    ADD CONSTRAINT districts_pkey PRIMARY KEY (id);


--
-- Name: document_links document_links_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.document_links
    ADD CONSTRAINT document_links_pkey PRIMARY KEY (id);


--
-- Name: document_types document_types_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.document_types
    ADD CONSTRAINT document_types_pkey PRIMARY KEY (id);


--
-- Name: document_types document_types_type_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.document_types
    ADD CONSTRAINT document_types_type_code_key UNIQUE (type_code);


--
-- Name: documents documents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.documents
    ADD CONSTRAINT documents_pkey PRIMARY KEY (id);


--
-- Name: event_categories event_categories_category_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_categories
    ADD CONSTRAINT event_categories_category_name_key UNIQUE (category_name);


--
-- Name: event_categories event_categories_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_categories
    ADD CONSTRAINT event_categories_pkey PRIMARY KEY (id);


--
-- Name: event_documents event_documents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_documents
    ADD CONSTRAINT event_documents_pkey PRIMARY KEY (id);


--
-- Name: event_guest_groups event_guest_groups_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_guest_groups
    ADD CONSTRAINT event_guest_groups_pkey PRIMARY KEY (id);


--
-- Name: event_guests event_guests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_guests
    ADD CONSTRAINT event_guests_pkey PRIMARY KEY (id);


--
-- Name: event_programmes event_programmes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_programmes
    ADD CONSTRAINT event_programmes_pkey PRIMARY KEY (id);


--
-- Name: event_requirements event_requirements_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_requirements
    ADD CONSTRAINT event_requirements_pkey PRIMARY KEY (id);


--
-- Name: event_schedules event_schedules_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_schedules
    ADD CONSTRAINT event_schedules_pkey PRIMARY KEY (id);


--
-- Name: event_service_assignments event_service_assignments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_service_assignments
    ADD CONSTRAINT event_service_assignments_pkey PRIMARY KEY (id);


--
-- Name: event_status_history event_status_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_status_history
    ADD CONSTRAINT event_status_history_pkey PRIMARY KEY (id);


--
-- Name: event_types event_types_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_types
    ADD CONSTRAINT event_types_pkey PRIMARY KEY (id);


--
-- Name: event_types event_types_type_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_types
    ADD CONSTRAINT event_types_type_name_key UNIQUE (type_name);


--
-- Name: event_vendor_assignments event_vendor_assignments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_vendor_assignments
    ADD CONSTRAINT event_vendor_assignments_pkey PRIMARY KEY (id);


--
-- Name: event_venue_spaces event_venue_spaces_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_venue_spaces
    ADD CONSTRAINT event_venue_spaces_pkey PRIMARY KEY (id);


--
-- Name: event_venues event_venues_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_venues
    ADD CONSTRAINT event_venues_pkey PRIMARY KEY (id);


--
-- Name: events events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT events_pkey PRIMARY KEY (id);


--
-- Name: accommodation_booking_allocation ex_accommodation_unit_no_overlap; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_allocation
    ADD CONSTRAINT ex_accommodation_unit_no_overlap EXCLUDE USING gist (unit_id WITH =, daterange(allocation_start, allocation_end, '[)'::text) WITH &&) WHERE (((unit_id IS NOT NULL) AND ((allocation_status)::text = ANY ((ARRAY['Held'::character varying, 'Confirmed'::character varying])::text[]))));


--
-- Name: financial_adjustments financial_adjustments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.financial_adjustments
    ADD CONSTRAINT financial_adjustments_pkey PRIMARY KEY (id);


--
-- Name: financial_transactions financial_transactions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.financial_transactions
    ADD CONSTRAINT financial_transactions_pkey PRIMARY KEY (id);


--
-- Name: identity_login_history identity_login_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_login_history
    ADD CONSTRAINT identity_login_history_pkey PRIMARY KEY (id);


--
-- Name: identity_permissions identity_permissions_permission_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_permissions
    ADD CONSTRAINT identity_permissions_permission_code_key UNIQUE (permission_code);


--
-- Name: identity_permissions identity_permissions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_permissions
    ADD CONSTRAINT identity_permissions_pkey PRIMARY KEY (id);


--
-- Name: identity_role_claims identity_role_claims_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_role_claims
    ADD CONSTRAINT identity_role_claims_pkey PRIMARY KEY (id);


--
-- Name: identity_role_permissions identity_role_permissions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_role_permissions
    ADD CONSTRAINT identity_role_permissions_pkey PRIMARY KEY (id);


--
-- Name: identity_roles identity_roles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_roles
    ADD CONSTRAINT identity_roles_pkey PRIMARY KEY (id);


--
-- Name: identity_roles identity_roles_role_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_roles
    ADD CONSTRAINT identity_roles_role_name_key UNIQUE (role_name);


--
-- Name: identity_security_events identity_security_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_security_events
    ADD CONSTRAINT identity_security_events_pkey PRIMARY KEY (id);


--
-- Name: identity_user_claims identity_user_claims_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_user_claims
    ADD CONSTRAINT identity_user_claims_pkey PRIMARY KEY (id);


--
-- Name: identity_user_logins identity_user_logins_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_user_logins
    ADD CONSTRAINT identity_user_logins_pkey PRIMARY KEY (id);


--
-- Name: identity_user_roles identity_user_roles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_user_roles
    ADD CONSTRAINT identity_user_roles_pkey PRIMARY KEY (id);


--
-- Name: identity_user_sessions identity_user_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_user_sessions
    ADD CONSTRAINT identity_user_sessions_pkey PRIMARY KEY (id);


--
-- Name: identity_user_tokens identity_user_tokens_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_user_tokens
    ADD CONSTRAINT identity_user_tokens_pkey PRIMARY KEY (id);


--
-- Name: identity_users identity_users_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_users
    ADD CONSTRAINT identity_users_email_key UNIQUE (email);


--
-- Name: identity_users identity_users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_users
    ADD CONSTRAINT identity_users_pkey PRIMARY KEY (id);


--
-- Name: invoice_items invoice_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.invoice_items
    ADD CONSTRAINT invoice_items_pkey PRIMARY KEY (id);


--
-- Name: invoices invoices_invoice_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.invoices
    ADD CONSTRAINT invoices_invoice_number_key UNIQUE (invoice_number);


--
-- Name: invoices invoices_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.invoices
    ADD CONSTRAINT invoices_pkey PRIMARY KEY (id);


--
-- Name: locations locations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.locations
    ADD CONSTRAINT locations_pkey PRIMARY KEY (id);


--
-- Name: notification_delivery_history notification_delivery_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_delivery_history
    ADD CONSTRAINT notification_delivery_history_pkey PRIMARY KEY (id);


--
-- Name: notification_preferences notification_preferences_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_preferences
    ADD CONSTRAINT notification_preferences_pkey PRIMARY KEY (id);


--
-- Name: notification_recipients notification_recipients_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_recipients
    ADD CONSTRAINT notification_recipients_pkey PRIMARY KEY (id);


--
-- Name: notification_templates notification_templates_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_templates
    ADD CONSTRAINT notification_templates_pkey PRIMARY KEY (id);


--
-- Name: notification_templates notification_templates_template_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_templates
    ADD CONSTRAINT notification_templates_template_code_key UNIQUE (template_code);


--
-- Name: notifications notifications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);


--
-- Name: payment_allocations payment_allocations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_allocations
    ADD CONSTRAINT payment_allocations_pkey PRIMARY KEY (id);


--
-- Name: payment_methods payment_methods_method_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_methods
    ADD CONSTRAINT payment_methods_method_code_key UNIQUE (method_code);


--
-- Name: payment_methods payment_methods_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_methods
    ADD CONSTRAINT payment_methods_pkey PRIMARY KEY (id);


--
-- Name: payment_records payment_records_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_records
    ADD CONSTRAINT payment_records_pkey PRIMARY KEY (id);


--
-- Name: refunds refunds_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.refunds
    ADD CONSTRAINT refunds_pkey PRIMARY KEY (id);


--
-- Name: review_moderation_history review_moderation_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_moderation_history
    ADD CONSTRAINT review_moderation_history_pkey PRIMARY KEY (id);


--
-- Name: review_ratings review_ratings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_ratings
    ADD CONSTRAINT review_ratings_pkey PRIMARY KEY (id);


--
-- Name: review_responses review_responses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_responses
    ADD CONSTRAINT review_responses_pkey PRIMARY KEY (id);


--
-- Name: reviews reviews_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_pkey PRIMARY KEY (id);


--
-- Name: scheduled_jobs scheduled_jobs_job_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.scheduled_jobs
    ADD CONSTRAINT scheduled_jobs_job_code_key UNIQUE (job_code);


--
-- Name: scheduled_jobs scheduled_jobs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.scheduled_jobs
    ADD CONSTRAINT scheduled_jobs_pkey PRIMARY KEY (id);


--
-- Name: service_availability service_availability_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_availability
    ADD CONSTRAINT service_availability_pkey PRIMARY KEY (id);


--
-- Name: service_categories service_categories_category_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_categories
    ADD CONSTRAINT service_categories_category_name_key UNIQUE (category_name);


--
-- Name: service_categories service_categories_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_categories
    ADD CONSTRAINT service_categories_pkey PRIMARY KEY (id);


--
-- Name: service_media service_media_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_media
    ADD CONSTRAINT service_media_pkey PRIMARY KEY (id);


--
-- Name: service_package_items service_package_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_package_items
    ADD CONSTRAINT service_package_items_pkey PRIMARY KEY (id);


--
-- Name: service_packages service_packages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_packages
    ADD CONSTRAINT service_packages_pkey PRIMARY KEY (id);


--
-- Name: service_pricing service_pricing_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_pricing
    ADD CONSTRAINT service_pricing_pkey PRIMARY KEY (id);


--
-- Name: service_variants service_variants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_variants
    ADD CONSTRAINT service_variants_pkey PRIMARY KEY (id);


--
-- Name: services services_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.services
    ADD CONSTRAINT services_pkey PRIMARY KEY (id);


--
-- Name: states states_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.states
    ADD CONSTRAINT states_pkey PRIMARY KEY (id);


--
-- Name: system_error_logs system_error_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_error_logs
    ADD CONSTRAINT system_error_logs_pkey PRIMARY KEY (id);


--
-- Name: system_features system_features_feature_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_features
    ADD CONSTRAINT system_features_feature_code_key UNIQUE (feature_code);


--
-- Name: system_features system_features_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_features
    ADD CONSTRAINT system_features_pkey PRIMARY KEY (id);


--
-- Name: system_modules system_modules_module_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_modules
    ADD CONSTRAINT system_modules_module_code_key UNIQUE (module_code);


--
-- Name: system_modules system_modules_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_modules
    ADD CONSTRAINT system_modules_pkey PRIMARY KEY (id);


--
-- Name: system_settings system_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_settings
    ADD CONSTRAINT system_settings_pkey PRIMARY KEY (id);


--
-- Name: system_settings system_settings_setting_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_settings
    ADD CONSTRAINT system_settings_setting_key_key UNIQUE (setting_key);


--
-- Name: accommodation_room_availability uq_room_availability; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_availability
    ADD CONSTRAINT uq_room_availability UNIQUE (room_type_id, availability_date);


--
-- Name: accommodation_room_type uq_room_type_property_pair; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_type
    ADD CONSTRAINT uq_room_type_property_pair UNIQUE (property_id, room_type_id);


--
-- Name: accommodation_unit uq_unit_property_pair; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_unit
    ADD CONSTRAINT uq_unit_property_pair UNIQUE (property_id, unit_id);


--
-- Name: vendor_addresses vendor_addresses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_addresses
    ADD CONSTRAINT vendor_addresses_pkey PRIMARY KEY (id);


--
-- Name: vendor_availability vendor_availability_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_availability
    ADD CONSTRAINT vendor_availability_pkey PRIMARY KEY (id);


--
-- Name: vendor_bank_accounts vendor_bank_accounts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_bank_accounts
    ADD CONSTRAINT vendor_bank_accounts_pkey PRIMARY KEY (id);


--
-- Name: vendor_categories vendor_categories_category_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_categories
    ADD CONSTRAINT vendor_categories_category_name_key UNIQUE (category_name);


--
-- Name: vendor_categories vendor_categories_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_categories
    ADD CONSTRAINT vendor_categories_pkey PRIMARY KEY (id);


--
-- Name: vendor_category_assignments vendor_category_assignments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_category_assignments
    ADD CONSTRAINT vendor_category_assignments_pkey PRIMARY KEY (id);


--
-- Name: vendor_commissions vendor_commissions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_commissions
    ADD CONSTRAINT vendor_commissions_pkey PRIMARY KEY (id);


--
-- Name: vendor_contacts vendor_contacts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_contacts
    ADD CONSTRAINT vendor_contacts_pkey PRIMARY KEY (id);


--
-- Name: vendor_documents vendor_documents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_documents
    ADD CONSTRAINT vendor_documents_pkey PRIMARY KEY (id);


--
-- Name: vendor_service_areas vendor_service_areas_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_service_areas
    ADD CONSTRAINT vendor_service_areas_pkey PRIMARY KEY (id);


--
-- Name: vendor_service_offerings vendor_service_offerings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_service_offerings
    ADD CONSTRAINT vendor_service_offerings_pkey PRIMARY KEY (id);


--
-- Name: vendor_settlements vendor_settlements_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_settlements
    ADD CONSTRAINT vendor_settlements_pkey PRIMARY KEY (id);


--
-- Name: vendor_status_history vendor_status_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_status_history
    ADD CONSTRAINT vendor_status_history_pkey PRIMARY KEY (id);


--
-- Name: vendor_verification vendor_verification_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_verification
    ADD CONSTRAINT vendor_verification_pkey PRIMARY KEY (id);


--
-- Name: vendors vendors_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendors
    ADD CONSTRAINT vendors_pkey PRIMARY KEY (id);


--
-- Name: idx_accommodation_availability_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_accommodation_availability_date ON public.accommodation_room_availability USING btree (availability_date);


--
-- Name: idx_accommodation_booking_dates; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_accommodation_booking_dates ON public.accommodation_booking USING btree (check_in_date, check_out_date);


--
-- Name: idx_accommodation_booking_guest; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_accommodation_booking_guest ON public.accommodation_booking USING btree (guest_id);


--
-- Name: idx_accommodation_booking_item; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_accommodation_booking_item ON public.accommodation_booking USING btree (booking_item_id);


--
-- Name: idx_accommodation_booking_property; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_accommodation_booking_property ON public.accommodation_booking USING btree (property_id);


--
-- Name: idx_accommodation_guest_customer; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_accommodation_guest_customer ON public.accommodation_guest USING btree (customer_id);


--
-- Name: idx_accommodation_payment_central; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_accommodation_payment_central ON public.accommodation_booking_payment USING btree (central_payment_id);


--
-- Name: idx_accommodation_pricing_unit; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_accommodation_pricing_unit ON public.accommodation_pricing USING btree (unit_id);


--
-- Name: idx_accommodation_property_vendor; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_accommodation_property_vendor ON public.accommodation_property USING btree (vendor_id);


--
-- Name: idx_accommodation_unit_availability_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_accommodation_unit_availability_date ON public.accommodation_unit_availability USING btree (availability_date);


--
-- Name: idx_booking_items_booking; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_booking_items_booking ON public.booking_items USING btree (booking_id);


--
-- Name: idx_booking_items_service; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_booking_items_service ON public.booking_items USING btree (service_id);


--
-- Name: idx_bookings_customer; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bookings_customer ON public.bookings USING btree (customer_id);


--
-- Name: idx_communication_logs_customer; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_communication_logs_customer ON public.communication_logs USING btree (customer_id);


--
-- Name: idx_event_schedules_event; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_schedules_event ON public.event_schedules USING btree (event_id);


--
-- Name: idx_events_customer; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_events_customer ON public.events USING btree (customer_id);


--
-- Name: idx_notifications_template; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notifications_template ON public.notifications USING btree (template_id);


--
-- Name: idx_payment_allocations_payment; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_payment_allocations_payment ON public.payment_allocations USING btree (payment_id);


--
-- Name: idx_payment_records_booking; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_payment_records_booking ON public.payment_records USING btree (booking_id);


--
-- Name: idx_reviews_vendor; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_reviews_vendor ON public.reviews USING btree (vendor_id);


--
-- Name: idx_vendor_service_offerings_vendor; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_vendor_service_offerings_vendor ON public.vendor_service_offerings USING btree (vendor_id);


--
-- Name: uq_accommodation_booking_item; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_accommodation_booking_item ON public.accommodation_booking USING btree (booking_item_id) WHERE (booking_item_id IS NOT NULL);


--
-- Name: uq_accommodation_central_payment; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_accommodation_central_payment ON public.accommodation_booking_payment USING btree (central_payment_id) WHERE (central_payment_id IS NOT NULL);


--
-- Name: uq_booking_reference; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_booking_reference ON public.bookings USING btree (booking_reference) WHERE (booking_reference IS NOT NULL);


--
-- Name: uq_currency_code; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_currency_code ON public.currencies USING btree (currency_code) WHERE (currency_code IS NOT NULL);


--
-- Name: uq_customers_user; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_customers_user ON public.customers USING btree (user_id) WHERE (user_id IS NOT NULL);


--
-- Name: uq_invoice_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_invoice_number ON public.invoices USING btree (invoice_number) WHERE (invoice_number IS NOT NULL);


--
-- Name: uq_payment_method_code; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_payment_method_code ON public.payment_methods USING btree (method_code) WHERE (method_code IS NOT NULL);


--
-- Name: accommodation_pricing accommodation_pricing_property_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_pricing
    ADD CONSTRAINT accommodation_pricing_property_id_fkey FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: accommodation_pricing accommodation_pricing_room_type_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_pricing
    ADD CONSTRAINT accommodation_pricing_room_type_id_fkey FOREIGN KEY (room_type_id) REFERENCES public.accommodation_room_type(room_type_id);


--
-- Name: accommodation_booking fk_accommodation_booking_booking_item_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking
    ADD CONSTRAINT fk_accommodation_booking_booking_item_id FOREIGN KEY (booking_item_id) REFERENCES public.booking_items(id);


--
-- Name: accommodation_booking_payment fk_accommodation_booking_payment_central_payment_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_payment
    ADD CONSTRAINT fk_accommodation_booking_payment_central_payment_id FOREIGN KEY (central_payment_id) REFERENCES public.payment_records(id);


--
-- Name: accommodation_booking_request fk_accommodation_booking_request_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_request
    ADD CONSTRAINT fk_accommodation_booking_request_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: accommodation_booking fk_accommodation_booking_room_type_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking
    ADD CONSTRAINT fk_accommodation_booking_room_type_id FOREIGN KEY (room_type_id) REFERENCES public.accommodation_room_type(room_type_id);


--
-- Name: accommodation_guest fk_accommodation_guest_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_guest
    ADD CONSTRAINT fk_accommodation_guest_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: accommodation_pricing fk_accommodation_pricing_unit_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_pricing
    ADD CONSTRAINT fk_accommodation_pricing_unit_id FOREIGN KEY (unit_id) REFERENCES public.accommodation_unit(unit_id);


--
-- Name: accommodation_property fk_accommodation_property_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_property
    ADD CONSTRAINT fk_accommodation_property_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: accommodation_unit fk_accommodation_unit_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_unit
    ADD CONSTRAINT fk_accommodation_unit_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: activity_logs fk_activity_logs_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.activity_logs
    ADD CONSTRAINT fk_activity_logs_user_id FOREIGN KEY (user_id) REFERENCES public.identity_users(id);


--
-- Name: accommodation_booking_allocation fk_allocation_booking; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_allocation
    ADD CONSTRAINT fk_allocation_booking FOREIGN KEY (booking_id) REFERENCES public.accommodation_booking(booking_id);


--
-- Name: accommodation_booking_allocation fk_allocation_room_type; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_allocation
    ADD CONSTRAINT fk_allocation_room_type FOREIGN KEY (room_type_id) REFERENCES public.accommodation_room_type(room_type_id);


--
-- Name: accommodation_booking_allocation fk_allocation_unit; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_allocation
    ADD CONSTRAINT fk_allocation_unit FOREIGN KEY (unit_id) REFERENCES public.accommodation_unit(unit_id);


--
-- Name: audit_logs fk_audit_logs_actor_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT fk_audit_logs_actor_user_id FOREIGN KEY (actor_user_id) REFERENCES public.identity_users(id);


--
-- Name: accommodation_room_availability fk_availability_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_availability
    ADD CONSTRAINT fk_availability_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: accommodation_room_availability fk_availability_room_type; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_availability
    ADD CONSTRAINT fk_availability_room_type FOREIGN KEY (room_type_id) REFERENCES public.accommodation_room_type(room_type_id);


--
-- Name: booking_assignments fk_booking_assignments_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_assignments
    ADD CONSTRAINT fk_booking_assignments_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: booking_assignments fk_booking_assignments_staff_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_assignments
    ADD CONSTRAINT fk_booking_assignments_staff_user_id FOREIGN KEY (staff_user_id) REFERENCES public.identity_users(id);


--
-- Name: booking_assignments fk_booking_assignments_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_assignments
    ADD CONSTRAINT fk_booking_assignments_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: booking_cancellations fk_booking_cancellations_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_cancellations
    ADD CONSTRAINT fk_booking_cancellations_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: booking_cancellations fk_booking_cancellations_cancelled_by; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_cancellations
    ADD CONSTRAINT fk_booking_cancellations_cancelled_by FOREIGN KEY (cancelled_by) REFERENCES public.identity_users(id);


--
-- Name: booking_confirmations fk_booking_confirmations_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_confirmations
    ADD CONSTRAINT fk_booking_confirmations_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: booking_confirmations fk_booking_confirmations_confirmed_by; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_confirmations
    ADD CONSTRAINT fk_booking_confirmations_confirmed_by FOREIGN KEY (confirmed_by) REFERENCES public.identity_users(id);


--
-- Name: accommodation_booking_coordination fk_booking_coordination_booking; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_coordination
    ADD CONSTRAINT fk_booking_coordination_booking FOREIGN KEY (booking_id) REFERENCES public.accommodation_booking(booking_id);


--
-- Name: accommodation_booking_fee fk_booking_fee_booking; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_fee
    ADD CONSTRAINT fk_booking_fee_booking FOREIGN KEY (booking_id) REFERENCES public.accommodation_booking(booking_id);


--
-- Name: accommodation_booking fk_booking_guest; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking
    ADD CONSTRAINT fk_booking_guest FOREIGN KEY (guest_id) REFERENCES public.accommodation_guest(guest_id);


--
-- Name: booking_items fk_booking_items_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_items
    ADD CONSTRAINT fk_booking_items_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: booking_items fk_booking_items_event_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_items
    ADD CONSTRAINT fk_booking_items_event_id FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: booking_items fk_booking_items_service_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_items
    ADD CONSTRAINT fk_booking_items_service_id FOREIGN KEY (service_id) REFERENCES public.services(id);


--
-- Name: booking_notes fk_booking_notes_author_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_notes
    ADD CONSTRAINT fk_booking_notes_author_user_id FOREIGN KEY (author_user_id) REFERENCES public.identity_users(id);


--
-- Name: booking_notes fk_booking_notes_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_notes
    ADD CONSTRAINT fk_booking_notes_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: booking_participants fk_booking_participants_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_participants
    ADD CONSTRAINT fk_booking_participants_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: booking_participants fk_booking_participants_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_participants
    ADD CONSTRAINT fk_booking_participants_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: accommodation_booking_payment fk_booking_payment_booking; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_payment
    ADD CONSTRAINT fk_booking_payment_booking FOREIGN KEY (booking_id) REFERENCES public.accommodation_booking(booking_id);


--
-- Name: accommodation_booking fk_booking_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking
    ADD CONSTRAINT fk_booking_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: accommodation_booking fk_booking_property_unit; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking
    ADD CONSTRAINT fk_booking_property_unit FOREIGN KEY (property_id, unit_id) REFERENCES public.accommodation_unit(property_id, unit_id);


--
-- Name: booking_requests fk_booking_requests_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_requests
    ADD CONSTRAINT fk_booking_requests_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: booking_requests fk_booking_requests_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_requests
    ADD CONSTRAINT fk_booking_requests_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: accommodation_booking_status_history fk_booking_status_history_booking; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_status_history
    ADD CONSTRAINT fk_booking_status_history_booking FOREIGN KEY (booking_id) REFERENCES public.accommodation_booking(booking_id);


--
-- Name: booking_status_history fk_booking_status_history_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_status_history
    ADD CONSTRAINT fk_booking_status_history_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: booking_status_history fk_booking_status_history_changed_by; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_status_history
    ADD CONSTRAINT fk_booking_status_history_changed_by FOREIGN KEY (changed_by) REFERENCES public.identity_users(id);


--
-- Name: bookings fk_bookings_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT fk_bookings_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: accommodation_cancellation_policy fk_cancellation_policy_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_cancellation_policy
    ADD CONSTRAINT fk_cancellation_policy_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: communication_logs fk_communication_logs_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.communication_logs
    ADD CONSTRAINT fk_communication_logs_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: communication_logs fk_communication_logs_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.communication_logs
    ADD CONSTRAINT fk_communication_logs_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: customer_addresses fk_customer_addresses_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_addresses
    ADD CONSTRAINT fk_customer_addresses_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: customer_contacts fk_customer_contacts_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_contacts
    ADD CONSTRAINT fk_customer_contacts_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: customer_enquiries fk_customer_enquiries_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_enquiries
    ADD CONSTRAINT fk_customer_enquiries_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: customer_notes fk_customer_notes_author_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_notes
    ADD CONSTRAINT fk_customer_notes_author_user_id FOREIGN KEY (author_user_id) REFERENCES public.identity_users(id);


--
-- Name: customer_notes fk_customer_notes_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_notes
    ADD CONSTRAINT fk_customer_notes_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: customer_preferences fk_customer_preferences_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_preferences
    ADD CONSTRAINT fk_customer_preferences_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: customer_service_fees fk_customer_service_fees_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customer_service_fees
    ADD CONSTRAINT fk_customer_service_fees_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: customers fk_customers_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.customers
    ADD CONSTRAINT fk_customers_user_id FOREIGN KEY (user_id) REFERENCES public.identity_users(id);


--
-- Name: districts fk_districts_state_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.districts
    ADD CONSTRAINT fk_districts_state_id FOREIGN KEY (state_id) REFERENCES public.states(id);


--
-- Name: document_links fk_document_links_document_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.document_links
    ADD CONSTRAINT fk_document_links_document_id FOREIGN KEY (document_id) REFERENCES public.documents(id);


--
-- Name: documents fk_documents_document_type_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.documents
    ADD CONSTRAINT fk_documents_document_type_id FOREIGN KEY (document_type_id) REFERENCES public.document_types(id);


--
-- Name: documents fk_documents_uploaded_by; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.documents
    ADD CONSTRAINT fk_documents_uploaded_by FOREIGN KEY (uploaded_by) REFERENCES public.identity_users(id);


--
-- Name: event_documents fk_event_documents_event_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_documents
    ADD CONSTRAINT fk_event_documents_event_id FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: event_guest_groups fk_event_guest_groups_event_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_guest_groups
    ADD CONSTRAINT fk_event_guest_groups_event_id FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: event_guests fk_event_guests_event_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_guests
    ADD CONSTRAINT fk_event_guests_event_id FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: event_guests fk_event_guests_group_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_guests
    ADD CONSTRAINT fk_event_guests_group_id FOREIGN KEY (group_id) REFERENCES public.event_guest_groups(id);


--
-- Name: event_programmes fk_event_programmes_event_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_programmes
    ADD CONSTRAINT fk_event_programmes_event_id FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: event_requirements fk_event_requirements_event_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_requirements
    ADD CONSTRAINT fk_event_requirements_event_id FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: event_schedules fk_event_schedules_event_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_schedules
    ADD CONSTRAINT fk_event_schedules_event_id FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: event_schedules fk_event_schedules_venue_space_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_schedules
    ADD CONSTRAINT fk_event_schedules_venue_space_id FOREIGN KEY (venue_space_id) REFERENCES public.event_venue_spaces(id);


--
-- Name: event_service_assignments fk_event_service_assignments_event_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_service_assignments
    ADD CONSTRAINT fk_event_service_assignments_event_id FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: event_service_assignments fk_event_service_assignments_service_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_service_assignments
    ADD CONSTRAINT fk_event_service_assignments_service_id FOREIGN KEY (service_id) REFERENCES public.services(id);


--
-- Name: event_status_history fk_event_status_history_changed_by; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_status_history
    ADD CONSTRAINT fk_event_status_history_changed_by FOREIGN KEY (changed_by) REFERENCES public.identity_users(id);


--
-- Name: event_status_history fk_event_status_history_event_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_status_history
    ADD CONSTRAINT fk_event_status_history_event_id FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: event_vendor_assignments fk_event_vendor_assignments_event_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_vendor_assignments
    ADD CONSTRAINT fk_event_vendor_assignments_event_id FOREIGN KEY (event_id) REFERENCES public.events(id);


--
-- Name: event_vendor_assignments fk_event_vendor_assignments_service_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_vendor_assignments
    ADD CONSTRAINT fk_event_vendor_assignments_service_id FOREIGN KEY (service_id) REFERENCES public.services(id);


--
-- Name: event_vendor_assignments fk_event_vendor_assignments_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_vendor_assignments
    ADD CONSTRAINT fk_event_vendor_assignments_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: event_venue_spaces fk_event_venue_spaces_venue_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_venue_spaces
    ADD CONSTRAINT fk_event_venue_spaces_venue_id FOREIGN KEY (venue_id) REFERENCES public.event_venues(id);


--
-- Name: event_venues fk_event_venues_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_venues
    ADD CONSTRAINT fk_event_venues_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: events fk_events_category_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT fk_events_category_id FOREIGN KEY (category_id) REFERENCES public.event_categories(id);


--
-- Name: events fk_events_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT fk_events_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: events fk_events_event_type_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT fk_events_event_type_id FOREIGN KEY (event_type_id) REFERENCES public.event_types(id);


--
-- Name: financial_adjustments fk_financial_adjustments_approved_by; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.financial_adjustments
    ADD CONSTRAINT fk_financial_adjustments_approved_by FOREIGN KEY (approved_by) REFERENCES public.identity_users(id);


--
-- Name: financial_adjustments fk_financial_adjustments_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.financial_adjustments
    ADD CONSTRAINT fk_financial_adjustments_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: financial_adjustments fk_financial_adjustments_transaction_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.financial_adjustments
    ADD CONSTRAINT fk_financial_adjustments_transaction_id FOREIGN KEY (transaction_id) REFERENCES public.financial_transactions(id);


--
-- Name: financial_transactions fk_financial_transactions_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.financial_transactions
    ADD CONSTRAINT fk_financial_transactions_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: financial_transactions fk_financial_transactions_payment_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.financial_transactions
    ADD CONSTRAINT fk_financial_transactions_payment_id FOREIGN KEY (payment_id) REFERENCES public.payment_records(id);


--
-- Name: identity_login_history fk_identity_login_history_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_login_history
    ADD CONSTRAINT fk_identity_login_history_user_id FOREIGN KEY (user_id) REFERENCES public.identity_users(id);


--
-- Name: identity_role_claims fk_identity_role_claims_role_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_role_claims
    ADD CONSTRAINT fk_identity_role_claims_role_id FOREIGN KEY (role_id) REFERENCES public.identity_roles(id);


--
-- Name: identity_role_permissions fk_identity_role_permissions_permission_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_role_permissions
    ADD CONSTRAINT fk_identity_role_permissions_permission_id FOREIGN KEY (permission_id) REFERENCES public.identity_permissions(id);


--
-- Name: identity_role_permissions fk_identity_role_permissions_role_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_role_permissions
    ADD CONSTRAINT fk_identity_role_permissions_role_id FOREIGN KEY (role_id) REFERENCES public.identity_roles(id);


--
-- Name: identity_security_events fk_identity_security_events_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_security_events
    ADD CONSTRAINT fk_identity_security_events_user_id FOREIGN KEY (user_id) REFERENCES public.identity_users(id);


--
-- Name: identity_user_claims fk_identity_user_claims_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_user_claims
    ADD CONSTRAINT fk_identity_user_claims_user_id FOREIGN KEY (user_id) REFERENCES public.identity_users(id);


--
-- Name: identity_user_logins fk_identity_user_logins_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_user_logins
    ADD CONSTRAINT fk_identity_user_logins_user_id FOREIGN KEY (user_id) REFERENCES public.identity_users(id);


--
-- Name: identity_user_roles fk_identity_user_roles_role_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_user_roles
    ADD CONSTRAINT fk_identity_user_roles_role_id FOREIGN KEY (role_id) REFERENCES public.identity_roles(id);


--
-- Name: identity_user_roles fk_identity_user_roles_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_user_roles
    ADD CONSTRAINT fk_identity_user_roles_user_id FOREIGN KEY (user_id) REFERENCES public.identity_users(id);


--
-- Name: identity_user_sessions fk_identity_user_sessions_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_user_sessions
    ADD CONSTRAINT fk_identity_user_sessions_user_id FOREIGN KEY (user_id) REFERENCES public.identity_users(id);


--
-- Name: identity_user_tokens fk_identity_user_tokens_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identity_user_tokens
    ADD CONSTRAINT fk_identity_user_tokens_user_id FOREIGN KEY (user_id) REFERENCES public.identity_users(id);


--
-- Name: invoice_items fk_invoice_items_invoice_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.invoice_items
    ADD CONSTRAINT fk_invoice_items_invoice_id FOREIGN KEY (invoice_id) REFERENCES public.invoices(id);


--
-- Name: invoices fk_invoices_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.invoices
    ADD CONSTRAINT fk_invoices_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: invoices fk_invoices_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.invoices
    ADD CONSTRAINT fk_invoices_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: locations fk_locations_district_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.locations
    ADD CONSTRAINT fk_locations_district_id FOREIGN KEY (district_id) REFERENCES public.districts(id);


--
-- Name: notification_delivery_history fk_notification_delivery_history_recipient_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_delivery_history
    ADD CONSTRAINT fk_notification_delivery_history_recipient_id FOREIGN KEY (recipient_id) REFERENCES public.notification_recipients(id);


--
-- Name: notification_preferences fk_notification_preferences_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_preferences
    ADD CONSTRAINT fk_notification_preferences_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: notification_recipients fk_notification_recipients_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_recipients
    ADD CONSTRAINT fk_notification_recipients_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: notification_recipients fk_notification_recipients_notification_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notification_recipients
    ADD CONSTRAINT fk_notification_recipients_notification_id FOREIGN KEY (notification_id) REFERENCES public.notifications(id);


--
-- Name: notifications fk_notifications_template_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT fk_notifications_template_id FOREIGN KEY (template_id) REFERENCES public.notification_templates(id);


--
-- Name: payment_allocations fk_payment_allocations_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_allocations
    ADD CONSTRAINT fk_payment_allocations_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: payment_allocations fk_payment_allocations_booking_item_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_allocations
    ADD CONSTRAINT fk_payment_allocations_booking_item_id FOREIGN KEY (booking_item_id) REFERENCES public.booking_items(id);


--
-- Name: payment_allocations fk_payment_allocations_payment_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_allocations
    ADD CONSTRAINT fk_payment_allocations_payment_id FOREIGN KEY (payment_id) REFERENCES public.payment_records(id);


--
-- Name: payment_records fk_payment_records_booking_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_records
    ADD CONSTRAINT fk_payment_records_booking_id FOREIGN KEY (booking_id) REFERENCES public.bookings(id);


--
-- Name: payment_records fk_payment_records_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_records
    ADD CONSTRAINT fk_payment_records_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: payment_records fk_payment_records_payment_method_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_records
    ADD CONSTRAINT fk_payment_records_payment_method_id FOREIGN KEY (payment_method_id) REFERENCES public.payment_methods(id);


--
-- Name: accommodation_cancellation_policy_assignment fk_policy_assignment_policy; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_cancellation_policy_assignment
    ADD CONSTRAINT fk_policy_assignment_policy FOREIGN KEY (policy_id) REFERENCES public.accommodation_cancellation_policy(policy_id);


--
-- Name: accommodation_cancellation_policy_assignment fk_policy_assignment_pricing; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_cancellation_policy_assignment
    ADD CONSTRAINT fk_policy_assignment_pricing FOREIGN KEY (pricing_id) REFERENCES public.accommodation_pricing(pricing_id);


--
-- Name: accommodation_cancellation_policy_assignment fk_policy_assignment_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_cancellation_policy_assignment
    ADD CONSTRAINT fk_policy_assignment_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: accommodation_cancellation_policy_assignment fk_policy_assignment_room_type; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_cancellation_policy_assignment
    ADD CONSTRAINT fk_policy_assignment_room_type FOREIGN KEY (room_type_id) REFERENCES public.accommodation_room_type(room_type_id);


--
-- Name: accommodation_property_amenity fk_property_amenity_amenity; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_property_amenity
    ADD CONSTRAINT fk_property_amenity_amenity FOREIGN KEY (amenity_id) REFERENCES public.accommodation_amenity(amenity_id);


--
-- Name: accommodation_property_amenity fk_property_amenity_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_property_amenity
    ADD CONSTRAINT fk_property_amenity_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: accommodation_property_image fk_property_image_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_property_image
    ADD CONSTRAINT fk_property_image_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: accommodation_provider_contact fk_provider_contact_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_provider_contact
    ADD CONSTRAINT fk_provider_contact_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: refunds fk_refunds_payment_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.refunds
    ADD CONSTRAINT fk_refunds_payment_id FOREIGN KEY (payment_id) REFERENCES public.payment_records(id);


--
-- Name: accommodation_booking_request fk_request_booking; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_request
    ADD CONSTRAINT fk_request_booking FOREIGN KEY (booking_id) REFERENCES public.accommodation_booking(booking_id);


--
-- Name: accommodation_booking_request fk_request_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_request
    ADD CONSTRAINT fk_request_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: accommodation_booking_request fk_request_room_type; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_request
    ADD CONSTRAINT fk_request_room_type FOREIGN KEY (room_type_id) REFERENCES public.accommodation_room_type(room_type_id);


--
-- Name: accommodation_booking_request fk_request_unit; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_booking_request
    ADD CONSTRAINT fk_request_unit FOREIGN KEY (unit_id) REFERENCES public.accommodation_unit(unit_id);


--
-- Name: review_moderation_history fk_review_moderation_history_moderator_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_moderation_history
    ADD CONSTRAINT fk_review_moderation_history_moderator_user_id FOREIGN KEY (moderator_user_id) REFERENCES public.identity_users(id);


--
-- Name: review_moderation_history fk_review_moderation_history_review_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_moderation_history
    ADD CONSTRAINT fk_review_moderation_history_review_id FOREIGN KEY (review_id) REFERENCES public.reviews(id);


--
-- Name: review_ratings fk_review_ratings_review_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_ratings
    ADD CONSTRAINT fk_review_ratings_review_id FOREIGN KEY (review_id) REFERENCES public.reviews(id);


--
-- Name: review_responses fk_review_responses_responder_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_responses
    ADD CONSTRAINT fk_review_responses_responder_user_id FOREIGN KEY (responder_user_id) REFERENCES public.identity_users(id);


--
-- Name: review_responses fk_review_responses_review_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_responses
    ADD CONSTRAINT fk_review_responses_review_id FOREIGN KEY (review_id) REFERENCES public.reviews(id);


--
-- Name: review_responses fk_review_responses_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_responses
    ADD CONSTRAINT fk_review_responses_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: reviews fk_reviews_booking_item_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT fk_reviews_booking_item_id FOREIGN KEY (booking_item_id) REFERENCES public.booking_items(id);


--
-- Name: reviews fk_reviews_customer_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT fk_reviews_customer_id FOREIGN KEY (customer_id) REFERENCES public.customers(id);


--
-- Name: reviews fk_reviews_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT fk_reviews_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: accommodation_room_amenity fk_room_amenity_amenity; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_amenity
    ADD CONSTRAINT fk_room_amenity_amenity FOREIGN KEY (amenity_id) REFERENCES public.accommodation_amenity(amenity_id);


--
-- Name: accommodation_room_amenity fk_room_amenity_room_type; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_amenity
    ADD CONSTRAINT fk_room_amenity_room_type FOREIGN KEY (room_type_id) REFERENCES public.accommodation_room_type(room_type_id);


--
-- Name: accommodation_room_amenity fk_room_amenity_unit; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_amenity
    ADD CONSTRAINT fk_room_amenity_unit FOREIGN KEY (unit_id) REFERENCES public.accommodation_unit(unit_id);


--
-- Name: accommodation_room_image fk_room_image_room_type; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_image
    ADD CONSTRAINT fk_room_image_room_type FOREIGN KEY (room_type_id) REFERENCES public.accommodation_room_type(room_type_id);


--
-- Name: accommodation_room_image fk_room_image_unit; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_image
    ADD CONSTRAINT fk_room_image_unit FOREIGN KEY (unit_id) REFERENCES public.accommodation_unit(unit_id);


--
-- Name: accommodation_room_type fk_room_type_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_room_type
    ADD CONSTRAINT fk_room_type_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: service_availability fk_service_availability_service_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_availability
    ADD CONSTRAINT fk_service_availability_service_id FOREIGN KEY (service_id) REFERENCES public.services(id);


--
-- Name: service_media fk_service_media_service_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_media
    ADD CONSTRAINT fk_service_media_service_id FOREIGN KEY (service_id) REFERENCES public.services(id);


--
-- Name: service_package_items fk_service_package_items_package_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_package_items
    ADD CONSTRAINT fk_service_package_items_package_id FOREIGN KEY (package_id) REFERENCES public.service_packages(id);


--
-- Name: service_package_items fk_service_package_items_service_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_package_items
    ADD CONSTRAINT fk_service_package_items_service_id FOREIGN KEY (service_id) REFERENCES public.services(id);


--
-- Name: service_package_items fk_service_package_items_variant_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_package_items
    ADD CONSTRAINT fk_service_package_items_variant_id FOREIGN KEY (variant_id) REFERENCES public.service_variants(id);


--
-- Name: service_pricing fk_service_pricing_service_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_pricing
    ADD CONSTRAINT fk_service_pricing_service_id FOREIGN KEY (service_id) REFERENCES public.services(id);


--
-- Name: service_pricing fk_service_pricing_variant_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_pricing
    ADD CONSTRAINT fk_service_pricing_variant_id FOREIGN KEY (variant_id) REFERENCES public.service_variants(id);


--
-- Name: service_variants fk_service_variants_service_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.service_variants
    ADD CONSTRAINT fk_service_variants_service_id FOREIGN KEY (service_id) REFERENCES public.services(id);


--
-- Name: services fk_services_category_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.services
    ADD CONSTRAINT fk_services_category_id FOREIGN KEY (category_id) REFERENCES public.service_categories(id);


--
-- Name: states fk_states_country_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.states
    ADD CONSTRAINT fk_states_country_id FOREIGN KEY (country_id) REFERENCES public.countries(id);


--
-- Name: system_features fk_system_features_module_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_features
    ADD CONSTRAINT fk_system_features_module_id FOREIGN KEY (module_id) REFERENCES public.system_modules(id);


--
-- Name: accommodation_unit_availability fk_unit_availability_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_unit_availability
    ADD CONSTRAINT fk_unit_availability_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: accommodation_unit_availability fk_unit_availability_unit; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_unit_availability
    ADD CONSTRAINT fk_unit_availability_unit FOREIGN KEY (unit_id) REFERENCES public.accommodation_unit(unit_id);


--
-- Name: accommodation_unit fk_unit_property_room_type; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_unit
    ADD CONSTRAINT fk_unit_property_room_type FOREIGN KEY (property_id, room_type_id) REFERENCES public.accommodation_room_type(property_id, room_type_id);


--
-- Name: vendor_addresses fk_vendor_addresses_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_addresses
    ADD CONSTRAINT fk_vendor_addresses_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendor_availability fk_vendor_availability_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_availability
    ADD CONSTRAINT fk_vendor_availability_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendor_bank_accounts fk_vendor_bank_accounts_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_bank_accounts
    ADD CONSTRAINT fk_vendor_bank_accounts_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendor_category_assignments fk_vendor_category_assignments_category_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_category_assignments
    ADD CONSTRAINT fk_vendor_category_assignments_category_id FOREIGN KEY (category_id) REFERENCES public.vendor_categories(id);


--
-- Name: vendor_category_assignments fk_vendor_category_assignments_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_category_assignments
    ADD CONSTRAINT fk_vendor_category_assignments_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendor_commissions fk_vendor_commissions_booking_item_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_commissions
    ADD CONSTRAINT fk_vendor_commissions_booking_item_id FOREIGN KEY (booking_item_id) REFERENCES public.booking_items(id);


--
-- Name: vendor_commissions fk_vendor_commissions_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_commissions
    ADD CONSTRAINT fk_vendor_commissions_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendor_contacts fk_vendor_contacts_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_contacts
    ADD CONSTRAINT fk_vendor_contacts_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendor_documents fk_vendor_documents_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_documents
    ADD CONSTRAINT fk_vendor_documents_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendor_service_areas fk_vendor_service_areas_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_service_areas
    ADD CONSTRAINT fk_vendor_service_areas_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendor_service_offerings fk_vendor_service_offerings_service_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_service_offerings
    ADD CONSTRAINT fk_vendor_service_offerings_service_id FOREIGN KEY (service_id) REFERENCES public.services(id);


--
-- Name: vendor_service_offerings fk_vendor_service_offerings_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_service_offerings
    ADD CONSTRAINT fk_vendor_service_offerings_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendor_settlements fk_vendor_settlements_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_settlements
    ADD CONSTRAINT fk_vendor_settlements_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendor_status_history fk_vendor_status_history_changed_by; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_status_history
    ADD CONSTRAINT fk_vendor_status_history_changed_by FOREIGN KEY (changed_by) REFERENCES public.identity_users(id);


--
-- Name: vendor_status_history fk_vendor_status_history_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_status_history
    ADD CONSTRAINT fk_vendor_status_history_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendor_verification fk_vendor_verification_reviewed_by; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_verification
    ADD CONSTRAINT fk_vendor_verification_reviewed_by FOREIGN KEY (reviewed_by) REFERENCES public.identity_users(id);


--
-- Name: vendor_verification fk_vendor_verification_vendor_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendor_verification
    ADD CONSTRAINT fk_vendor_verification_vendor_id FOREIGN KEY (vendor_id) REFERENCES public.vendors(id);


--
-- Name: vendors fk_vendors_owner_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vendors
    ADD CONSTRAINT fk_vendors_owner_user_id FOREIGN KEY (owner_user_id) REFERENCES public.identity_users(id);


--
-- Name: accommodation_availability_verification fk_verification_property; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_availability_verification
    ADD CONSTRAINT fk_verification_property FOREIGN KEY (property_id) REFERENCES public.accommodation_property(property_id);


--
-- Name: accommodation_availability_verification fk_verification_room_type; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_availability_verification
    ADD CONSTRAINT fk_verification_room_type FOREIGN KEY (room_type_id) REFERENCES public.accommodation_room_type(room_type_id);


--
-- Name: accommodation_availability_verification fk_verification_unit; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accommodation_availability_verification
    ADD CONSTRAINT fk_verification_unit FOREIGN KEY (unit_id) REFERENCES public.accommodation_unit(unit_id);


--
-- PostgreSQL database dump complete
--

\unrestrict 1TtpWsmS0mV4tzQzGtuph3gJ0hxDH0u2YAqkJd6gLEqciAvluBhH782Cs9GPeuB

