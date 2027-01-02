# Coverage of the 120 mapped tables

This register groups the 30 December 2026 [schema snapshot](schema.sql) by integration responsibility. These are review groupings, independent of the twelve modules reported at handover. Each link opens the corresponding column definition in the data dictionary. Read the [gap analysis](workflow-gap-analysis.md) for the actual workflow decisions.

Area | Tables | Columns | Disposition | Main check
---|---:|---:|---|---
Identity | 12 | 74 | Extend | Separate operation scopes, membership, normalized identifiers and revocation.
Customers | 6 | 45 | Extend | Profile, contact consent and verified access to one booking.
Vendors | 11 | 72 | Extend | Ownership, moderation, scoped offers and date closures.
Catalog | 8 | 51 | Extend | Price and media must resolve to the approved provider revision.
Stay catalog | 12 | 149 | Reuse and validate | Verify resource ownership, effective periods and pricing rules.
Stay inventory | 4 | 45 | Strengthen | Lock the correct resource. Prevent overlap and duplicate release.
Stay transactions | 7 | 102 | Strengthen | Connect requests, guests and confirmed stays to commerce. Reconcile local fees and payments.
Shared commerce | 9 | 67 | Extend | Item-level assignment, state, accepted quotes and cancellation decisions.
Venue scheduling | 3 | 19 | Strengthen | Reference the space from an item and prevent active overlaps.
Event planning | 11 | 67 | Defer | Retain for optional event context. Events need not be created for every checkout.
Finance | 12 | 94 | Strengthen | Keep central payment ownership. Gate adjustments, payouts and refunds separately.
Delivery | 7 | 50 | Extend | Add dispatch idempotency, contact purpose, privacy and event links.
Media and documents | 3 | 19 | Reuse and validate | Require scope, protected storage and publication rights.
Geography and currency | 5 | 26 | Reuse and validate | Confirm authorized reference values before catalog writes.
Operations | 6 | 38 | Strengthen | Review audit immutability, settings ownership and sensitive log redaction.
Reviews | 4 | 29 | Defer | Require fulfilled booking ownership and moderation before publication.
**Total** | **120** | **947** | |

## Identity

[identity_login_history](data-dictionary.md#identity_login_history) · [identity_permissions](data-dictionary.md#identity_permissions) · [identity_role_claims](data-dictionary.md#identity_role_claims) · [identity_role_permissions](data-dictionary.md#identity_role_permissions) · [identity_roles](data-dictionary.md#identity_roles) · [identity_security_events](data-dictionary.md#identity_security_events) · [identity_user_claims](data-dictionary.md#identity_user_claims) · [identity_user_logins](data-dictionary.md#identity_user_logins) · [identity_user_roles](data-dictionary.md#identity_user_roles) · [identity_user_sessions](data-dictionary.md#identity_user_sessions) · [identity_user_tokens](data-dictionary.md#identity_user_tokens) · [identity_users](data-dictionary.md#identity_users)

## Customers

[customer_addresses](data-dictionary.md#customer_addresses) · [customer_contacts](data-dictionary.md#customer_contacts) · [customer_enquiries](data-dictionary.md#customer_enquiries) · [customer_notes](data-dictionary.md#customer_notes) · [customer_preferences](data-dictionary.md#customer_preferences) · [customers](data-dictionary.md#customers)

## Vendors

[vendor_addresses](data-dictionary.md#vendor_addresses) · [vendor_availability](data-dictionary.md#vendor_availability) · [vendor_categories](data-dictionary.md#vendor_categories) · [vendor_category_assignments](data-dictionary.md#vendor_category_assignments) · [vendor_contacts](data-dictionary.md#vendor_contacts) · [vendor_documents](data-dictionary.md#vendor_documents) · [vendor_service_areas](data-dictionary.md#vendor_service_areas) · [vendor_service_offerings](data-dictionary.md#vendor_service_offerings) · [vendor_status_history](data-dictionary.md#vendor_status_history) · [vendor_verification](data-dictionary.md#vendor_verification) · [vendors](data-dictionary.md#vendors)

## Catalog

[service_availability](data-dictionary.md#service_availability) · [service_categories](data-dictionary.md#service_categories) · [service_media](data-dictionary.md#service_media) · [service_package_items](data-dictionary.md#service_package_items) · [service_packages](data-dictionary.md#service_packages) · [service_pricing](data-dictionary.md#service_pricing) · [service_variants](data-dictionary.md#service_variants) · [services](data-dictionary.md#services)

## Stay catalog

[accommodation_amenity](data-dictionary.md#accommodation_amenity) · [accommodation_cancellation_policy](data-dictionary.md#accommodation_cancellation_policy) · [accommodation_cancellation_policy_assignment](data-dictionary.md#accommodation_cancellation_policy_assignment) · [accommodation_pricing](data-dictionary.md#accommodation_pricing) · [accommodation_property](data-dictionary.md#accommodation_property) · [accommodation_property_amenity](data-dictionary.md#accommodation_property_amenity) · [accommodation_property_image](data-dictionary.md#accommodation_property_image) · [accommodation_provider_contact](data-dictionary.md#accommodation_provider_contact) · [accommodation_room_amenity](data-dictionary.md#accommodation_room_amenity) · [accommodation_room_image](data-dictionary.md#accommodation_room_image) · [accommodation_room_type](data-dictionary.md#accommodation_room_type) · [accommodation_unit](data-dictionary.md#accommodation_unit)

## Stay inventory

[accommodation_availability_verification](data-dictionary.md#accommodation_availability_verification) · [accommodation_booking_allocation](data-dictionary.md#accommodation_booking_allocation) · [accommodation_room_availability](data-dictionary.md#accommodation_room_availability) · [accommodation_unit_availability](data-dictionary.md#accommodation_unit_availability)

## Stay transactions

[accommodation_booking](data-dictionary.md#accommodation_booking) · [accommodation_booking_coordination](data-dictionary.md#accommodation_booking_coordination) · [accommodation_booking_fee](data-dictionary.md#accommodation_booking_fee) · [accommodation_booking_payment](data-dictionary.md#accommodation_booking_payment) · [accommodation_booking_request](data-dictionary.md#accommodation_booking_request) · [accommodation_booking_status_history](data-dictionary.md#accommodation_booking_status_history) · [accommodation_guest](data-dictionary.md#accommodation_guest)

## Shared commerce

[booking_assignments](data-dictionary.md#booking_assignments) · [booking_cancellations](data-dictionary.md#booking_cancellations) · [booking_confirmations](data-dictionary.md#booking_confirmations) · [booking_items](data-dictionary.md#booking_items) · [booking_notes](data-dictionary.md#booking_notes) · [booking_participants](data-dictionary.md#booking_participants) · [booking_requests](data-dictionary.md#booking_requests) · [booking_status_history](data-dictionary.md#booking_status_history) · [bookings](data-dictionary.md#bookings)

## Venue scheduling

[event_schedules](data-dictionary.md#event_schedules) · [event_venue_spaces](data-dictionary.md#event_venue_spaces) · [event_venues](data-dictionary.md#event_venues)

## Event planning

[event_categories](data-dictionary.md#event_categories) · [event_documents](data-dictionary.md#event_documents) · [event_guest_groups](data-dictionary.md#event_guest_groups) · [event_guests](data-dictionary.md#event_guests) · [event_programmes](data-dictionary.md#event_programmes) · [event_requirements](data-dictionary.md#event_requirements) · [event_service_assignments](data-dictionary.md#event_service_assignments) · [event_status_history](data-dictionary.md#event_status_history) · [event_types](data-dictionary.md#event_types) · [event_vendor_assignments](data-dictionary.md#event_vendor_assignments) · [events](data-dictionary.md#events)

## Finance

[customer_service_fees](data-dictionary.md#customer_service_fees) · [financial_adjustments](data-dictionary.md#financial_adjustments) · [financial_transactions](data-dictionary.md#financial_transactions) · [invoice_items](data-dictionary.md#invoice_items) · [invoices](data-dictionary.md#invoices) · [payment_allocations](data-dictionary.md#payment_allocations) · [payment_methods](data-dictionary.md#payment_methods) · [payment_records](data-dictionary.md#payment_records) · [refunds](data-dictionary.md#refunds) · [vendor_bank_accounts](data-dictionary.md#vendor_bank_accounts) · [vendor_commissions](data-dictionary.md#vendor_commissions) · [vendor_settlements](data-dictionary.md#vendor_settlements)

## Delivery

[communication_logs](data-dictionary.md#communication_logs) · [notification_delivery_history](data-dictionary.md#notification_delivery_history) · [notification_preferences](data-dictionary.md#notification_preferences) · [notification_recipients](data-dictionary.md#notification_recipients) · [notification_templates](data-dictionary.md#notification_templates) · [notifications](data-dictionary.md#notifications) · [scheduled_jobs](data-dictionary.md#scheduled_jobs)

## Media and documents

[document_links](data-dictionary.md#document_links) · [document_types](data-dictionary.md#document_types) · [documents](data-dictionary.md#documents)

## Geography and currency

[countries](data-dictionary.md#countries) · [currencies](data-dictionary.md#currencies) · [districts](data-dictionary.md#districts) · [locations](data-dictionary.md#locations) · [states](data-dictionary.md#states)

## Operations

[activity_logs](data-dictionary.md#activity_logs) · [audit_logs](data-dictionary.md#audit_logs) · [system_error_logs](data-dictionary.md#system_error_logs) · [system_features](data-dictionary.md#system_features) · [system_modules](data-dictionary.md#system_modules) · [system_settings](data-dictionary.md#system_settings)

## Reviews

[review_moderation_history](data-dictionary.md#review_moderation_history) · [review_ratings](data-dictionary.md#review_ratings) · [review_responses](data-dictionary.md#review_responses) · [reviews](data-dictionary.md#reviews)
