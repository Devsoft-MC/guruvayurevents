# PostgreSQL integration plan for review

**31 December 2026 · Proposed contracts and acceptance tests**

The [assessment](workflow-gap-analysis.md) supports a staged transition from local demo files to the existing PostgreSQL model. Keep the demo as an isolated test fixture. Start with read-only projections against a restored copy. Enable writes only after the foundation review and explicit schema approval described in the [README](../../README.md#read-only-schema-assessment). No migration is included here.

## Phase 1 — Staff-only integration

Follow the [launch scope](../../README.md#phase-1--staff-only-operations). Start with staff sign-in and permissions. Prioritize the staff enquiry inbox and manual follow-up. Allow authorized staff to maintain customer and vendor records without external accounts, manage listings and availability, enter bookings, record quote decisions, and confirm or cancel items. Record the staff member responsible for each change.

Test saving an unpriced enquiry, finding it in the staff inbox after restart and completing a booking with only a staff login and no payment record and verify that unauthorized users cannot access staff operations. Allow anonymous enquiry submission. Defer other customer and vendor interfaces, accounts, guest access codes and self-service API routes to Phase 2. The diagram, permissions and API proposals below span both phases.

## Dependencies and proposed relationships

Read arrows as prerequisites. Each service owns its resource checks and fulfilment. Commerce owns the shared reference, line items and transaction boundary. The web and mobile clients call the same versioned API.

```mermaid
flowchart TD
    I[Identity and scoped permissions] --> C[Customers and guest grants]
    I --> V[Vendor memberships and in-house operators]
    V --> L[Approved offerings and price revisions]
    L --> R[Service resources and calendars]
    L --> B[Basket and booking items]
    C --> B
    B --> Q[Quotes and customer decisions]
    Q --> F[Confirmation and cancellation review]
    R --> F
    F --> P[Collections and reconciliation]
    F --> D[Delivery and audit history]
    P --> D
```

The following reconciles the [logical ERD](../architecture/initial-erd.md) with the [existing foreign keys](relationship-audit.md). Names starting with **proposed** identify missing responsibilities. Exact storage and column names are open for review.

```mermaid
erDiagram
    identity_users ||--o| customers : "optional account"
    identity_users ||--o{ proposed_memberships : "acts through"
    vendors ||--o{ proposed_memberships : "scopes"
    vendors ||--o{ vendor_service_offerings : "supplies"
    services ||--o{ vendor_service_offerings : "classifies"
    vendor_service_offerings ||--o{ proposed_revisions : "versioned as"
    customers ||--o{ bookings : "customer or guest"
    bookings ||--o{ proposed_access_grants : "guest verification"
    bookings ||--|{ booking_items : "submitted lines"
    proposed_revisions ||--o{ booking_items : "approved terms"
    booking_items ||--o{ proposed_item_events : "state history"
    booking_items ||--o{ proposed_quotes : "versioned offers"
    booking_items ||--o{ proposed_cancel_reviews : "decisions"
    booking_items ||--o| accommodation_booking : "stay only"
    accommodation_booking ||--o{ accommodation_booking_allocation : "inventory"
    booking_items ||--o{ proposed_resource_reservations : "scheduled resources"
    bookings ||--o{ payment_records : "recorded funds"
    payment_records ||--o{ payment_allocations : "distributed as"
    booking_items ||--o{ payment_allocations : "same parent booking"
    payment_records ||--o{ refunds : "bounded by balance"
```

Cardinality is the proposed submitted-state invariant. Some existing foreign keys accept nulls. For the two in-house services resolve the authorized operation rather than requiring external membership or approval. Resource reservations in the diagram represent the distinct stay, space, artist, crew, fleet and capacity rules documented in the assessment.

## Permission matrix

The server must check both the action and the target. Derive the actor from a validated session, resolve membership and resource ownership from persisted relationships, and deny unspecified access. Use separate public, customer, vendor, staff and finance projections. Check again inside the command transaction after acquiring locks.

| Principal | Visible records | Commands | Limits and revocation |
| --- | --- | --- | --- |
| Anonymous visitor | Published listings, public prices and aggregate availability | Submit a guest basket, request a verification message | No booking lookup by reference alone. Return the same response for unknown contacts. |
| Verified guest | One granted booking and its items | Respond to own offers, request eligible cancellation, explicitly link that booking | Expiry, consumption and revocation checked on the server. Linking ends guest access. |
| Customer | Bookings of the authenticated customer and explicitly linked records | Checkout, accept or decline own quotes, request cancellation | Never infer ownership from matching email, phone or display name. |
| Pending vendor | Own onboarding details and unpublished drafts | Edit contacts, submit a revision | No booking, availability or payment access. |
| Approved vendor member | Own offerings, calendars, assigned items and associated recorded totals | Propose changes, close free dates, respond to requests, issue item quotes | Require current membership and published scope. No sibling items, staff records, self-approval or settlement posting. Final confirmation depends on owner decision. |
| Flower staff | Ambadi flower items and preparation schedule | Quote, confirm eligible items, review cancellations and advance flower stages | Deny fleet, other services and settlement posting. |
| Transport staff | Vinayaka trips, driver and vehicle roster | Quote, reserve an available driver and vehicle after acceptance, review cancellations, advance trips | Deny flower and external vendor operations and settlement posting. |
| Operations | All services, vendors, pending reviews and booking items | Moderate businesses and listings, manage inventory, confirm, decide cancellations | Deny credential administration, permission grants and settlement posting. |
| Finance | Minimal confirmed items, payment evidence and balances | Record and reconcile authorized collections | No operational changes, guest documents, service notes or implicit refund power. |
| Owner administrator | Cross-operation oversight, audit and account management | Grant or revoke staff rights, manage vendor access, exercise explicitly granted operational and finance rights | Audit sensitive changes. No private shortcut, demo reset or universal content publishing privilege in production. |
| Publishing and automation | Explicit content scopes from the [README](../../README.md#core-permission-areas) | Separate create, review, approve, publish, schedule and AI permissions | No booking access by default. AI cannot approve, publish or send. |

Pause, credential reset, membership removal and role changes must invalidate affected access on the next request. Never authorize by a client-supplied vendor ID. The same rule applies to list counts, document downloads, exports, detail URLs and background work.

## Proposed API slices and exit tests

Paths below are proposals relative to `/api/v1`. None are deployed business endpoints. Use DTOs with allowlisted fields. Return validation failures separately from authorization failures and version or availability conflicts. Keep secrets out of URLs and logs. Carry a unique command key for retryable writes and the expected revision for decisions.

| Order | Slice and representative contract | Acceptance evidence required |
| --- | --- | --- |
| 0 | **Operational baseline.** See the [Contabo recovery and logical restore results](recovery-report.md). Track off-server backups and runtime privileges separately. | Verify cluster identity, volume, recoverability, PostgreSQL version, readiness, grants, extensions, row counts, schema drift and migration history. Compare a fresh export with the reviewed SQL. Rehearse a full restore. |
| 1 | **Read-only access.** `GET /me`, `GET /catalog`, `GET /catalog/{offering}` on an isolated copy. | EF parity on PostgreSQL 18. An unapproved, paused, unassigned or superseded offer stays hidden. Demo fallback cannot expose staff fixtures. |
| 2 | **Identity and organizations.** `POST /sessions`, `DELETE /sessions/current`, `POST /vendor-applications`, `POST /staff/memberships`. | Two vendors with similar names cannot read or change each other's records. Duplicate grants fail. A revoked session and a stale privilege fail immediately. Test all permission rows with direct API calls. |
| 3 | **Catalog.** `POST /vendor/offerings/{id}/revisions`, `POST /staff/revisions/{id}/decisions`, `PUT /vendor/availability/{date}`. | Review the revision actually submitted. Reject stale approval. Keep the previous version visible until approval. Test pause versus checkout and closure versus confirmation. |
| 4 | **Commerce and customer access.** `POST /bookings`, `GET /me/bookings`, `POST /guest-grants`, `POST /guest-grants/verify`, `POST /items/{id}/quotes`, `POST /quotes/{id}/decision`. | Retry a mixed basket once without duplicate records. A single stale price rolls everything back. Verify duplicate code use, expiry, wrong booking, concurrent linking and cross-account denial. A quote is bound to one item, version, amount and currency. |
| 5 | **First write workflow.** `POST /items/{id}/confirm`, `POST /items/{id}/cancellation-requests`, `POST /cancellation-requests/{id}/decision` for accommodation, then halls. | Race two requests for the last room or space. Check neighboring stays, missing nights, holds, property mismatch, full-day conflicts, duplicate cancellation, failed changes and unchanged inventory during review. |
| 6 | **Remaining services.** Typed item commands for flower preparation, fleet assignment, appointments, photography coverage and catering service. | Test invalid stage jumps, missing quote acceptance, simultaneous driver and vehicle conflicts, artist add-on duration, crew overlap, meal capacity races and tenant isolation. Reconfirm pending requests against current availability. |
| 7 | **Optional future accounting.** Internal payment records and reconciliation are outside launch scope. | Verify that staff can receive, follow up and close enquiries without payment details or provider configuration. |
| 8 | **Rollout.** Enable tested workflows by environment and service. | Review generated SQL, backups and rollback plan. Reconcile counts and balances on staging. Exercise UAT, backup restore, monitoring and rollback before routing customer writes. |

Stages 0–8 describe database dependencies. The README delivery milestones remain the product schedule. CMS design can proceed independently after identity scope is agreed.

## Transaction and migration rules

1. **Submit.** In one transaction authorize the actor, validate approved revisions, calculate totals and create the header, items, snapshots, history and delivery work. Pending requests hold no inventory. Replaying the same command returns the original result. Reject reuse of that key with a different payload.
2. **Confirm.** Lock the item and relevant resource keys in a consistent order. Recheck scope, accepted terms, closures, allocation state and capacity. Record exactly one reservation and status transition. If any dependency fails, roll back the whole command. External delivery happens after commit.
3. **Cancel.** Keep resources reserved during review. On approval, transition only eligible allocations and release each once. Never use a second call to the room release function as a retry strategy. Rejection keeps the booking intact. Coordinate payment recording and cancellation using the same item lock.
4. **Collect.** Record actual funds centrally and allocate to items under a payment lock. A partial collection leaves a balance. Refunds and cancellations require distinct permissions and state. A cancelled item alone does not imply refunded money.
5. **Change the schema only after review.** Inspect actual rows for orphans, duplicates, invalid periods and null states. Propose compatible additions, explicit data repairs, validation and later enforcement in separate steps. Preserve existing functions, partial unique indexes and the physical-unit exclusion. Compare query plans before adding indexes on authorization, history, time-range and reconciliation paths. No automatic startup migrations.

## Separate workstreams

- **CMS and SEO.** The snapshot lacks a content revision and publishing model. Propose versioned pages, articles and videos, localized routes, canonical metadata, redirects, sitemap state, media rights, decision history and schedules. Render only approved revisions on public routes. Test stale approvals, self-approval restrictions, slug collisions, redirects and scheduled publishing.
- **Notifications and AI.** Reuse templates and delivery history. Define an outbox key per event, recipient and channel. A retry must not send twice. Defer AI provider, retention, channel credentials and social jobs until reviewed.
- **Mobile.** Keep contracts usable by web and mobile clients. Validate the mobile proof of concept separately.
