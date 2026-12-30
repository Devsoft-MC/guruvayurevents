# Relationship audit

The 172 foreign keys below were validated in the PostgreSQL catalog on 30 December 2026. With zero rows, the assessment covers structure only. See the [dictionary](data-dictionary.md) for nullability, checks and indexes.

## Booking and inventory

- **Shared booking ownership.** The intended path is `bookings.id → booking_items.booking_id`, then `booking_items.id → accommodation_booking.booking_item_id`. The last link is unique when present but optional. Require it on confirmation and reconcile the guest's optional customer with the booking customer. Define which booking reference goes to the customer.
- **Property consistency.** Units have a composite property and room-type reference. Room availability and stay bookings reference their property and room type separately. They can name a room type from another property. Validate the pair, the allocation's property and the stay dates together. Consider composite references after review.
- **Allocation safety.** Allocation rows require exactly one of unit or room type. The GiST constraint blocks overlapping Held and Confirmed unit stays using check-in inclusive and check-out exclusive dates. A null status bypasses that predicate. A null quantity passes the positive quantity check. Require both in the application and review making them mandatory in PostgreSQL. Never sell a physical unit again through a pool.
- **Repeated checks.** Stay dates have two equivalent checks. Room availability repeats nonnegative checks and combines them in a balance check. Review dependencies before any cleanup.

## Finance and access

- **Payment ownership.** The optional unique central payment reference on accommodation payments points to `payment_records`. Count money once in the central ledger. Check the payment, item and booking agree before posting. All three references and the amount on `payment_allocations` accept nulls. Check cumulative allocations and refunds in a transaction under a payment lock.
- **Tenant boundaries.** No table has row-level security enabled. Scope every vendor operation through verified membership and property ownership. Deny vendor access to unassigned properties. Test cross-vendor reads and writes. Restrict guest ID numbers and bank details in APIs, logs and exports.
- **Coverage.** The draft ERD describes workflows beyond the table names in this snapshot. Identify which generic services and event tables cover each vertical, CMS publication and approval history before adding structures. The reported 12 business modules cannot be inferred from the single public schema alone.

## Foreign key inventory

Source table | Constraint | Definition
---|---|---
`accommodation_availability_verification` | `fk_verification_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_availability_verification` | `fk_verification_room_type` | `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
`accommodation_availability_verification` | `fk_verification_unit` | `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
`accommodation_booking` | `fk_accommodation_booking_booking_item_id` | `FOREIGN KEY (booking_item_id) REFERENCES booking_items(id)`
`accommodation_booking` | `fk_accommodation_booking_room_type_id` | `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
`accommodation_booking` | `fk_booking_guest` | `FOREIGN KEY (guest_id) REFERENCES accommodation_guest(guest_id)`
`accommodation_booking` | `fk_booking_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_booking` | `fk_booking_property_unit` | `FOREIGN KEY (property_id, unit_id) REFERENCES accommodation_unit(property_id, unit_id)`
`accommodation_booking_allocation` | `fk_allocation_booking` | `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
`accommodation_booking_allocation` | `fk_allocation_room_type` | `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
`accommodation_booking_allocation` | `fk_allocation_unit` | `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
`accommodation_booking_coordination` | `fk_booking_coordination_booking` | `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
`accommodation_booking_fee` | `fk_booking_fee_booking` | `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
`accommodation_booking_payment` | `fk_accommodation_booking_payment_central_payment_id` | `FOREIGN KEY (central_payment_id) REFERENCES payment_records(id)`
`accommodation_booking_payment` | `fk_booking_payment_booking` | `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
`accommodation_booking_request` | `fk_accommodation_booking_request_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`accommodation_booking_request` | `fk_request_booking` | `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
`accommodation_booking_request` | `fk_request_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_booking_request` | `fk_request_room_type` | `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
`accommodation_booking_request` | `fk_request_unit` | `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
`accommodation_booking_status_history` | `fk_booking_status_history_booking` | `FOREIGN KEY (booking_id) REFERENCES accommodation_booking(booking_id)`
`accommodation_cancellation_policy` | `fk_cancellation_policy_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_cancellation_policy_assignment` | `fk_policy_assignment_policy` | `FOREIGN KEY (policy_id) REFERENCES accommodation_cancellation_policy(policy_id)`
`accommodation_cancellation_policy_assignment` | `fk_policy_assignment_pricing` | `FOREIGN KEY (pricing_id) REFERENCES accommodation_pricing(pricing_id)`
`accommodation_cancellation_policy_assignment` | `fk_policy_assignment_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_cancellation_policy_assignment` | `fk_policy_assignment_room_type` | `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
`accommodation_guest` | `fk_accommodation_guest_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`accommodation_pricing` | `accommodation_pricing_property_id_fkey` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_pricing` | `accommodation_pricing_room_type_id_fkey` | `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
`accommodation_pricing` | `fk_accommodation_pricing_unit_id` | `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
`accommodation_property` | `fk_accommodation_property_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`accommodation_property_amenity` | `fk_property_amenity_amenity` | `FOREIGN KEY (amenity_id) REFERENCES accommodation_amenity(amenity_id)`
`accommodation_property_amenity` | `fk_property_amenity_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_property_image` | `fk_property_image_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_provider_contact` | `fk_provider_contact_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_room_amenity` | `fk_room_amenity_amenity` | `FOREIGN KEY (amenity_id) REFERENCES accommodation_amenity(amenity_id)`
`accommodation_room_amenity` | `fk_room_amenity_room_type` | `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
`accommodation_room_amenity` | `fk_room_amenity_unit` | `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
`accommodation_room_availability` | `fk_availability_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_room_availability` | `fk_availability_room_type` | `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
`accommodation_room_image` | `fk_room_image_room_type` | `FOREIGN KEY (room_type_id) REFERENCES accommodation_room_type(room_type_id)`
`accommodation_room_image` | `fk_room_image_unit` | `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
`accommodation_room_type` | `fk_room_type_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_unit` | `fk_accommodation_unit_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_unit` | `fk_unit_property_room_type` | `FOREIGN KEY (property_id, room_type_id) REFERENCES accommodation_room_type(property_id, room_type_id)`
`accommodation_unit_availability` | `fk_unit_availability_property` | `FOREIGN KEY (property_id) REFERENCES accommodation_property(property_id)`
`accommodation_unit_availability` | `fk_unit_availability_unit` | `FOREIGN KEY (unit_id) REFERENCES accommodation_unit(unit_id)`
`activity_logs` | `fk_activity_logs_user_id` | `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
`audit_logs` | `fk_audit_logs_actor_user_id` | `FOREIGN KEY (actor_user_id) REFERENCES identity_users(id)`
`booking_assignments` | `fk_booking_assignments_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`booking_assignments` | `fk_booking_assignments_staff_user_id` | `FOREIGN KEY (staff_user_id) REFERENCES identity_users(id)`
`booking_assignments` | `fk_booking_assignments_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`booking_cancellations` | `fk_booking_cancellations_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`booking_cancellations` | `fk_booking_cancellations_cancelled_by` | `FOREIGN KEY (cancelled_by) REFERENCES identity_users(id)`
`booking_confirmations` | `fk_booking_confirmations_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`booking_confirmations` | `fk_booking_confirmations_confirmed_by` | `FOREIGN KEY (confirmed_by) REFERENCES identity_users(id)`
`booking_items` | `fk_booking_items_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`booking_items` | `fk_booking_items_event_id` | `FOREIGN KEY (event_id) REFERENCES events(id)`
`booking_items` | `fk_booking_items_service_id` | `FOREIGN KEY (service_id) REFERENCES services(id)`
`booking_notes` | `fk_booking_notes_author_user_id` | `FOREIGN KEY (author_user_id) REFERENCES identity_users(id)`
`booking_notes` | `fk_booking_notes_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`booking_participants` | `fk_booking_participants_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`booking_participants` | `fk_booking_participants_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`booking_requests` | `fk_booking_requests_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`booking_requests` | `fk_booking_requests_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`booking_status_history` | `fk_booking_status_history_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`booking_status_history` | `fk_booking_status_history_changed_by` | `FOREIGN KEY (changed_by) REFERENCES identity_users(id)`
`bookings` | `fk_bookings_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`communication_logs` | `fk_communication_logs_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`communication_logs` | `fk_communication_logs_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`customer_addresses` | `fk_customer_addresses_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`customer_contacts` | `fk_customer_contacts_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`customer_enquiries` | `fk_customer_enquiries_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`customer_notes` | `fk_customer_notes_author_user_id` | `FOREIGN KEY (author_user_id) REFERENCES identity_users(id)`
`customer_notes` | `fk_customer_notes_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`customer_preferences` | `fk_customer_preferences_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`customer_service_fees` | `fk_customer_service_fees_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`customers` | `fk_customers_user_id` | `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
`districts` | `fk_districts_state_id` | `FOREIGN KEY (state_id) REFERENCES states(id)`
`document_links` | `fk_document_links_document_id` | `FOREIGN KEY (document_id) REFERENCES documents(id)`
`documents` | `fk_documents_document_type_id` | `FOREIGN KEY (document_type_id) REFERENCES document_types(id)`
`documents` | `fk_documents_uploaded_by` | `FOREIGN KEY (uploaded_by) REFERENCES identity_users(id)`
`event_documents` | `fk_event_documents_event_id` | `FOREIGN KEY (event_id) REFERENCES events(id)`
`event_guest_groups` | `fk_event_guest_groups_event_id` | `FOREIGN KEY (event_id) REFERENCES events(id)`
`event_guests` | `fk_event_guests_event_id` | `FOREIGN KEY (event_id) REFERENCES events(id)`
`event_guests` | `fk_event_guests_group_id` | `FOREIGN KEY (group_id) REFERENCES event_guest_groups(id)`
`event_programmes` | `fk_event_programmes_event_id` | `FOREIGN KEY (event_id) REFERENCES events(id)`
`event_requirements` | `fk_event_requirements_event_id` | `FOREIGN KEY (event_id) REFERENCES events(id)`
`event_schedules` | `fk_event_schedules_event_id` | `FOREIGN KEY (event_id) REFERENCES events(id)`
`event_schedules` | `fk_event_schedules_venue_space_id` | `FOREIGN KEY (venue_space_id) REFERENCES event_venue_spaces(id)`
`event_service_assignments` | `fk_event_service_assignments_event_id` | `FOREIGN KEY (event_id) REFERENCES events(id)`
`event_service_assignments` | `fk_event_service_assignments_service_id` | `FOREIGN KEY (service_id) REFERENCES services(id)`
`event_status_history` | `fk_event_status_history_changed_by` | `FOREIGN KEY (changed_by) REFERENCES identity_users(id)`
`event_status_history` | `fk_event_status_history_event_id` | `FOREIGN KEY (event_id) REFERENCES events(id)`
`event_vendor_assignments` | `fk_event_vendor_assignments_event_id` | `FOREIGN KEY (event_id) REFERENCES events(id)`
`event_vendor_assignments` | `fk_event_vendor_assignments_service_id` | `FOREIGN KEY (service_id) REFERENCES services(id)`
`event_vendor_assignments` | `fk_event_vendor_assignments_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`event_venue_spaces` | `fk_event_venue_spaces_venue_id` | `FOREIGN KEY (venue_id) REFERENCES event_venues(id)`
`event_venues` | `fk_event_venues_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`events` | `fk_events_category_id` | `FOREIGN KEY (category_id) REFERENCES event_categories(id)`
`events` | `fk_events_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`events` | `fk_events_event_type_id` | `FOREIGN KEY (event_type_id) REFERENCES event_types(id)`
`financial_adjustments` | `fk_financial_adjustments_approved_by` | `FOREIGN KEY (approved_by) REFERENCES identity_users(id)`
`financial_adjustments` | `fk_financial_adjustments_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`financial_adjustments` | `fk_financial_adjustments_transaction_id` | `FOREIGN KEY (transaction_id) REFERENCES financial_transactions(id)`
`financial_transactions` | `fk_financial_transactions_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`financial_transactions` | `fk_financial_transactions_payment_id` | `FOREIGN KEY (payment_id) REFERENCES payment_records(id)`
`identity_login_history` | `fk_identity_login_history_user_id` | `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
`identity_role_claims` | `fk_identity_role_claims_role_id` | `FOREIGN KEY (role_id) REFERENCES identity_roles(id)`
`identity_role_permissions` | `fk_identity_role_permissions_permission_id` | `FOREIGN KEY (permission_id) REFERENCES identity_permissions(id)`
`identity_role_permissions` | `fk_identity_role_permissions_role_id` | `FOREIGN KEY (role_id) REFERENCES identity_roles(id)`
`identity_security_events` | `fk_identity_security_events_user_id` | `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
`identity_user_claims` | `fk_identity_user_claims_user_id` | `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
`identity_user_logins` | `fk_identity_user_logins_user_id` | `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
`identity_user_roles` | `fk_identity_user_roles_role_id` | `FOREIGN KEY (role_id) REFERENCES identity_roles(id)`
`identity_user_roles` | `fk_identity_user_roles_user_id` | `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
`identity_user_sessions` | `fk_identity_user_sessions_user_id` | `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
`identity_user_tokens` | `fk_identity_user_tokens_user_id` | `FOREIGN KEY (user_id) REFERENCES identity_users(id)`
`invoice_items` | `fk_invoice_items_invoice_id` | `FOREIGN KEY (invoice_id) REFERENCES invoices(id)`
`invoices` | `fk_invoices_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`invoices` | `fk_invoices_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`locations` | `fk_locations_district_id` | `FOREIGN KEY (district_id) REFERENCES districts(id)`
`notification_delivery_history` | `fk_notification_delivery_history_recipient_id` | `FOREIGN KEY (recipient_id) REFERENCES notification_recipients(id)`
`notification_preferences` | `fk_notification_preferences_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`notification_recipients` | `fk_notification_recipients_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`notification_recipients` | `fk_notification_recipients_notification_id` | `FOREIGN KEY (notification_id) REFERENCES notifications(id)`
`notifications` | `fk_notifications_template_id` | `FOREIGN KEY (template_id) REFERENCES notification_templates(id)`
`payment_allocations` | `fk_payment_allocations_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`payment_allocations` | `fk_payment_allocations_booking_item_id` | `FOREIGN KEY (booking_item_id) REFERENCES booking_items(id)`
`payment_allocations` | `fk_payment_allocations_payment_id` | `FOREIGN KEY (payment_id) REFERENCES payment_records(id)`
`payment_records` | `fk_payment_records_booking_id` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)`
`payment_records` | `fk_payment_records_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`payment_records` | `fk_payment_records_payment_method_id` | `FOREIGN KEY (payment_method_id) REFERENCES payment_methods(id)`
`refunds` | `fk_refunds_payment_id` | `FOREIGN KEY (payment_id) REFERENCES payment_records(id)`
`review_moderation_history` | `fk_review_moderation_history_moderator_user_id` | `FOREIGN KEY (moderator_user_id) REFERENCES identity_users(id)`
`review_moderation_history` | `fk_review_moderation_history_review_id` | `FOREIGN KEY (review_id) REFERENCES reviews(id)`
`review_ratings` | `fk_review_ratings_review_id` | `FOREIGN KEY (review_id) REFERENCES reviews(id)`
`review_responses` | `fk_review_responses_responder_user_id` | `FOREIGN KEY (responder_user_id) REFERENCES identity_users(id)`
`review_responses` | `fk_review_responses_review_id` | `FOREIGN KEY (review_id) REFERENCES reviews(id)`
`review_responses` | `fk_review_responses_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`reviews` | `fk_reviews_booking_item_id` | `FOREIGN KEY (booking_item_id) REFERENCES booking_items(id)`
`reviews` | `fk_reviews_customer_id` | `FOREIGN KEY (customer_id) REFERENCES customers(id)`
`reviews` | `fk_reviews_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`service_availability` | `fk_service_availability_service_id` | `FOREIGN KEY (service_id) REFERENCES services(id)`
`service_media` | `fk_service_media_service_id` | `FOREIGN KEY (service_id) REFERENCES services(id)`
`service_package_items` | `fk_service_package_items_package_id` | `FOREIGN KEY (package_id) REFERENCES service_packages(id)`
`service_package_items` | `fk_service_package_items_service_id` | `FOREIGN KEY (service_id) REFERENCES services(id)`
`service_package_items` | `fk_service_package_items_variant_id` | `FOREIGN KEY (variant_id) REFERENCES service_variants(id)`
`service_pricing` | `fk_service_pricing_service_id` | `FOREIGN KEY (service_id) REFERENCES services(id)`
`service_pricing` | `fk_service_pricing_variant_id` | `FOREIGN KEY (variant_id) REFERENCES service_variants(id)`
`service_variants` | `fk_service_variants_service_id` | `FOREIGN KEY (service_id) REFERENCES services(id)`
`services` | `fk_services_category_id` | `FOREIGN KEY (category_id) REFERENCES service_categories(id)`
`states` | `fk_states_country_id` | `FOREIGN KEY (country_id) REFERENCES countries(id)`
`system_features` | `fk_system_features_module_id` | `FOREIGN KEY (module_id) REFERENCES system_modules(id)`
`vendor_addresses` | `fk_vendor_addresses_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendor_availability` | `fk_vendor_availability_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendor_bank_accounts` | `fk_vendor_bank_accounts_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendor_category_assignments` | `fk_vendor_category_assignments_category_id` | `FOREIGN KEY (category_id) REFERENCES vendor_categories(id)`
`vendor_category_assignments` | `fk_vendor_category_assignments_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendor_commissions` | `fk_vendor_commissions_booking_item_id` | `FOREIGN KEY (booking_item_id) REFERENCES booking_items(id)`
`vendor_commissions` | `fk_vendor_commissions_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendor_contacts` | `fk_vendor_contacts_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendor_documents` | `fk_vendor_documents_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendor_service_areas` | `fk_vendor_service_areas_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendor_service_offerings` | `fk_vendor_service_offerings_service_id` | `FOREIGN KEY (service_id) REFERENCES services(id)`
`vendor_service_offerings` | `fk_vendor_service_offerings_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendor_settlements` | `fk_vendor_settlements_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendor_status_history` | `fk_vendor_status_history_changed_by` | `FOREIGN KEY (changed_by) REFERENCES identity_users(id)`
`vendor_status_history` | `fk_vendor_status_history_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendor_verification` | `fk_vendor_verification_reviewed_by` | `FOREIGN KEY (reviewed_by) REFERENCES identity_users(id)`
`vendor_verification` | `fk_vendor_verification_vendor_id` | `FOREIGN KEY (vendor_id) REFERENCES vendors(id)`
`vendors` | `fk_vendors_owner_user_id` | `FOREIGN KEY (owner_user_id) REFERENCES identity_users(id)`
