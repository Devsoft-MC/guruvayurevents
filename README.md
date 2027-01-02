# Guruvayur Events

Guruvayur Events is a mobile-first service marketplace for pilgrims, wedding families, and visitors. The platform connects customers with approved accommodation, wedding hall, flower and garland, transportation, bridal makeup, photography, and catering services in and around Guruvayur.

This README is the final, authoritative product and architecture baseline for the repository. The **Guruvayur_Events_AI_Development_Handoff.docx** is supporting historical context only; where the two differ, this README takes precedence.

> **Database foundation in place.** PostgreSQL already contains 120 tables across 12 modules according to the handover. The [Phase 0 assessment](docs/database/validation-report.md) verified the table count on 30 December 2026. EF Core mappings and the migration baseline passed local verification. Production rollout and business workflows are pending.
>
> **Start with a [read-only schema assessment](#read-only-schema-assessment).** Do not recreate, drop, rename or restructure existing tables without explicit approval. Review the foundation plan before implementing business features.

## Confirmed Product Scope

### Phase 1 — Staff-only operations

The initial goal is to get each customer's requirements to authorized admin staff for manual follow-up. Only the owner and authorized staff use the operations dashboard. No customer or vendor account is required.

1. Customers can submit the public enquiry form without signing in. Staff can use the same form to enter the customer's name, phone or WhatsApp number, requested services, preferred dates or times, relevant details such as guest count or pickup location, and special requests. Allow uncertain dates and prices.
2. Save the enquiry with a reference and show it as **New** in the staff inbox. Receiving an enquiry does not reserve inventory or confirm a booking.
3. Staff contact the customer, check availability with suppliers, agree on pricing and arrange payment directly. Track follow-up notes and the outcome in the inbox.
4. Staff can confirm a booking after checking availability or close the enquiry if the customer declines. Neither action requires a payment record.

There is no payment gateway or online checkout in the launch workflow. Staff handle money outside the app. Payment tracking, reconciliation and refund automation are optional future work. Staff sign-in, permissions and reliable database storage for enquiries are launch priorities.

### Phase 2 — Customer and vendor self-service

Apart from anonymous enquiry submission, defer customer and vendor self-service until Phase 2, including registration, sign-in, public booking and checkout, booking history, vendor onboarding and listing management by vendors. Keep the existing demo flows for future reference. Phase 1 must work end to end without customer or vendor action in the app.

The feature descriptions below cover the longer-term product. The staff-only scope takes precedence for Phase 1.

### Ownership and operations

**Ambadi Flowers owns Guruvayur Events.** The same owner also runs **Vinayaka Tours**. Both businesses operate exclusive in-house services on the marketplace. Keep their service assignments and display names configurable and maintain separate orders, staff permissions and reporting for each operation. Owner administrators oversee both services and the external vendor network.

External vendor registration and approval apply to accommodation, wedding halls, bridal makeup, photography and catering. In-house operations do not require external vendor approval. Review commission and settlement rules separately for each business model.

### Customer Services

- **Accommodation:** approved hotels, guest houses, homestays, serviced or independent apartments, villas, full homes and dormitories; room or stay-unit types; availability; booking requests or instant booking when supported; pay-at-property settlement; and secure guest access.
- **Wedding halls:** approved halls, date/time-slot inventory, availability searches, quotations or reservations.
- **Flowers and garlands:** operated by **Ambadi Flowers**.
- **Transportation:** operated by **Vinayaka Tours**.
- **Bridal makeup:** approved makeup artists or studios, service packages, availability, enquiries, quotations and bookings.
- **Photography:** approved photography and videography providers, event packages, availability, enquiries, quotations and bookings.
- **Catering:** approved caterers, menus and packages, guest-count and dietary requirements, availability, enquiries, quotations and bookings.

### Customer Experience

- Guest booking without requiring an account
- Optional customer accounts
- Secure guest-booking retrieval through OTP or a short-lived secure link
- Phone and WhatsApp enquiry links
- Responsive public, administration and vendor experiences on the web
- Web access for customers, with the Android and iOS applications as the primary customer experience
- .NET MAUI Blazor Hybrid remains the proposed mobile technology, subject to an early proof of concept

### Vendor and Operations Experience

- Separate approval of vendors and each listing
- Organization-scoped vendor access
- Vendor/partner enquiry and booking management
- Manual payment arrangements by staff outside the app
- Enquiry and booking status history and cancellations
- Audit trails for sensitive administrative actions

## Brand Direction

The visual direction is **Classic Heritage**:

- Primary maroon: `#681C32`
- Gold: `#C69C45`
- Green: `#176B58`
- Ivory: `#FFF8EB`
- Traditional serif typography
- Krishna flute and peacock-feather brand motifs

Final design assets and implementation require brand-owner approval.

## Homepage Design Reference

The latest owner-supplied homepage mockup is the implementation baseline for the public website. It uses the Classic Heritage brand direction and a mobile-first responsive adaptation of the following desktop layout:

- **Header:** Guruvayur Events logo, primary links for Stays, Wedding Halls, Services, and Guides & Vlogs, plus a Sign in action.
- **Hero:** Guruvayur heritage imagery, the headline “Plan your Guruvayur visit,” and supporting copy positioning the platform as one place for stays, wedding venues and trusted local services.
- **Quick search panel:** tabs for Stays, Wedding Halls, Flowers and Transport. The selected service displays its relevant search or enquiry fields. Stays includes check-in, check-out and guest fields, a Search stays action, guest-booking reassurance and Find my booking access.
- **Service discovery:** seven prominent cards for Apartments & Stays, Wedding Halls, Flowers & Garlands by Ambadi Flowers, Transportation by Vinayaka Tours, Bridal Makeup, Photography and Catering.
- **Stay discovery:** quick links for Apartments, Hotels, Homestays and Villas.
- **Guides & Vlogs:** featured blog and vlog cards with clear content-type labels, calls to action, and captions/transcript availability for video content.
- **Vendor acquisition:** a “List your business” section inviting relevant local providers to apply to Guruvayur Events.
- **Footer:** repeated primary navigation, Call support and WhatsApp help actions.

The Services navigation must expose all applicable service categories, including Bridal Makeup, Photography and Catering, even though the hero quick-search panel highlights only the four most common booking paths. All imagery, provider claims and partner branding used in production must be approved and must follow the media-rights and content-governance requirements in this document.

## Recommended Architecture

The proposed architecture is a modular monolith with a single secured PostgreSQL-backed API.

| Layer | Proposed Technology |
|---|---|
| Public and operations web | Blazor Web App with SEO-friendly public rendering plus responsive administration and vendor workflows |
| Customer mobile app | Primary customer channel using .NET MAUI Blazor Hybrid, subject to an early proof of concept |
| Backend API | ASP.NET Core Web API, versioned and documented with OpenAPI |
| Core | Clean Architecture boundaries and modular application use cases |
| Data | PostgreSQL and Entity Framework Core migrations |
| Identity | ASP.NET Core Identity, roles and granular permissions |
| Operations | Docker on the confirmed Contabo VPS, external object storage for media, and monitored off-server backups |
| Background jobs | Hangfire or Quartz.NET |
| AI and social integration | Audited AI-assistance services and adapters for approved social-media APIs |

Contabo capacity and deployment configuration, AI provider and social-media providers must be confirmed before their respective implementation work.

## PostgreSQL Database Handover

The [31 December workflow gap analysis](docs/database/workflow-gap-analysis.md) compares the customer, vendor, staff and seven service demos with the restored schema. Review the [120-table coverage register](docs/database/table-coverage.md) and [integration plan, permission matrix and acceptance tests](docs/database/integration-roadmap.md) before preparing migrations. The [31 December recovery report](docs/database/recovery-report.md) confirms API readiness, a tested logical backup and a matching live schema. All 120 production tables were empty. The separate [development database](docs/database/development.md) now contains a one-time import of the local demo. The web demo still uses JSON.

See the [data dictionary](docs/database/data-dictionary.md), [relationship audit](docs/database/relationship-audit.md) and [EF Core integration plan](docs/database/ef-core-integration-plan.md).

The team created and updated the schema through DBeaver. The handover records the following results from PostgreSQL. Verify them against the target database before integration.

| Object | Reported result |
|---|---|
| Tables | 120 across 12 modules, including 23 accommodation tables and 97 others |
| Primary keys | 120 verified |
| Foreign keys | 172 verified |
| Other constraints | 303 classified as `NOT NULL` in Phase 0 |
| Room inventory functions | 2 verified to exist, end-to-end tests pending |
| Table contents | All 120 tables empty on 30 December 2026. Recheck before changes. |

These counts alone cannot establish business correctness or production readiness. The [planned bounded contexts](#planned-bounded-contexts) describe application responsibilities. Confirm how they map to the 12 database modules during assessment.

### Read-only schema assessment

1. Inspect the existing database before generating application code. Use PostgreSQL catalogs or `pg_dump --schema-only` to document columns, types, primary and foreign keys, indexes, constraints, functions and identity sequences. Check row counts separately and compare constraints with the Phase 0 snapshot.
2. Compare the resulting data dictionary with the [initial ERD](docs/architecture/initial-erd.md) and product requirements. Document missing relationships, incorrect constraints, duplicate business logic and integration risks. Reuse the existing customer, vendor, booking and payment records across services.
3. Present the assessment and implementation plan for review. Document proposed changes before preparing migrations. Obtain explicit approval before changing existing structures.
4. After review, map the existing tables and relationships using EF Core Fluent API. Establish a migration baseline that leaves existing objects intact. Check generated SQL for unintended changes before applying any migration.

### EF Core mapping details

| Area | Existing conventions to preserve |
|---|---|
| Accommodation keys | `accommodation_property.property_id`, `accommodation_room_type.room_type_id`, `accommodation_booking.booking_id` |
| Shared keys | `customers.id`, `vendors.id`, `bookings.id`, `booking_items.id` |
| Timestamps | Some existing columns use `timestamp without time zone`. Newer tables generally use `timestamptz`. |
| Money | Some accommodation columns use `numeric(12,2)`. Newer financial columns generally use `numeric(18,2)`. |

Map each column as stored. Review time zone semantics and financial precision before proposing standardization.

### Accommodation schema

The team added the five missing accommodation tables and their keys, linked `accommodation_unit.room_type_id` to room types, and added booking and room-image foreign keys. They also added inventory quantity checks, booking allocation validation and a constraint against overlapping individual-unit allocations.

After creating the other 97 tables, the team ran three SQL batches. All reported success. They added foreign keys for the new modules, linked accommodation to shared modules, then added validation constraints, unique indexes and performance indexes.

<details>
<summary>All 23 accommodation tables</summary>

1. `accommodation_property`
2. `accommodation_room_type`
3. `accommodation_unit`
4. `accommodation_provider_contact`
5. `accommodation_amenity`
6. `accommodation_property_amenity`
7. `accommodation_room_amenity`
8. `accommodation_property_image`
9. `accommodation_room_image`
10. `accommodation_room_availability`
11. `accommodation_unit_availability`
12. `accommodation_availability_verification`
13. `accommodation_pricing`
14. `accommodation_booking`
15. `accommodation_booking_request`
16. `accommodation_booking_allocation`
17. `accommodation_booking_coordination`
18. `accommodation_booking_status_history`
19. `accommodation_guest`
20. `accommodation_booking_payment`
21. `accommodation_booking_fee`
22. `accommodation_cancellation_policy`
23. `accommodation_cancellation_policy_assignment`

</details>

### Accommodation operating rules

- **Inventory.** Hotels and lodges can pool rooms by type. Apartments, villas and homestays can track individual units. A property may use both models, but each physical unit must count only once.
- **Availability.** Authorized Guruvayur Events staff manage availability centrally. Support manual updates, scheduled reminders and verification history. Flag expired checks for reconfirmation.
- **Bookings.** Staff approve customer modification requests. Update allocations and inventory together when confirming, changing or cancelling a stay.
- **Pricing.** Staff manage standard, seasonal, festival, weekend and negotiated rates centrally. Allow authorized overrides and retain the price agreed for each booking.
- **Payments.** Staff arrange payments and refunds manually. Any future internal accounting features are independent of enquiry intake.
- **Cancellation.** Support platform defaults, property and room-type policies, seasonal restrictions and authorized overrides. Save the applicable policy at confirmation.

### Room inventory functions

Both functions take `p_room_type_id BIGINT`, `p_check_in DATE`, `p_check_out DATE` and `p_quantity INTEGER`, in that order, and return `BOOLEAN`.

- `public.reserve_accommodation_rooms` reduces daily room-type inventory for the requested stay. It raises an exception if a required date is missing or inventory is insufficient.
- `public.release_accommodation_rooms` restores inventory when a reservation changes or is cancelled.

**Neither function tracks which booking owns the inventory.** Record allocation ownership in the same transaction as the inventory change. Make reservation and release idempotent so retries cannot reserve or restore the same rooms twice.

### Validation before production

- **Bookings and inventory.** Verify booking items belong to the correct booking and accommodation allocations. Test concurrent requests for the last room and the same unit, duplicate releases, missing dates, insufficient inventory and rollback of failed modifications.
- **Finance.** Validate payment allocations, prevent duplicate accounting and excessive refunds, reconcile vendor settlements and preserve financial audit history.
- **Identity and security.** Review ASP.NET Core Identity compatibility, enforce role-based permissions, protect customer identity documents and vendor bank details, and audit sensitive operations.

## Planned Bounded Contexts

- **Identity:** users, roles, permissions, sessions and vendor memberships
- **Customers:** profiles, guest contacts and verification
- **Partners and catalog:** vendors, documents, listings and approval records
- **Accommodation:** hotels, guest houses, homestays, apartments, villas, full homes and dormitories; properties, stay-unit types, physical units, inventory, rates and availability
- **Wedding halls:** halls, slots, pricing and reservations
- **Flowers:** catalog products, variants, orders, custom quotes and delivery windows
- **Transport:** requests, quotes, vehicles, driver assignments and trips
- **Bridal makeup:** artists or studios, packages, add-ons, schedules, quotes and appointments
- **Photography:** providers, photo and video packages, coverage schedules, deliverables, quotes and bookings
- **Catering:** caterers, menus, packages, guest counts, dietary requirements, service schedules, quotes and bookings
- **Commerce:** shared bookings, status history, payments, refunds and ledgers
- **Content and SEO:** posts, revisions, metadata, approval requests and schedules
- **Operations:** notifications, enquiries, contact activity, audit logs and settings

Booking identifiers and lifecycle concepts may be shared, but accommodation, halls, flowers, transport, bridal makeup, photography and catering must retain their own availability and fulfillment models.

## SEO Marketing and Content Publishing

Because the customer experience is **100% online**, SEO-led discovery is a primary acquisition channel rather than a secondary feature.

The application will include separate, mobile-first editorial facilities for:

- **Blog publishing:** long-form service guides, destination information, event planning articles and customer education, with creation, review and publication supported from mobile devices.
- **Vlog publishing:** mobile-first video capture or upload and hosted or embedded video content, with thumbnails, captions, transcripts, author information and related-service links.
- **SEO landing content:** location pages, service pages and topic clusters linked from blog and vlog content.

Public content must be factual, indexable and useful to real customers. It must not use fabricated reviews, ratings, availability or pricing.

### Accommodation and Apartment Discovery

Accommodation search and landing pages must distinguish the property from the bookable stay unit:

```text
Vendor
  -> Accommodation Property
      -> Stay Unit Type
          -> Physical Unit or Inventory Pool
          -> Availability
          -> Rate
          -> Booking
```

A stay unit may be a private room, shared room, dormitory bed, studio, one-bedroom apartment, two-bedroom apartment, three-bedroom apartment, larger apartment, villa or full home. Apartment data must support bedroom and bathroom counts, guest capacity, bed configuration, kitchen, living/dining areas, entire-unit or shared occupancy, floor, lift, parking, air conditioning, cooking and laundry facilities, minimum stay and vendor-approved nightly, weekly or monthly rates where offered.

Customers must be able to discover accommodation by property type, unit type, bedroom count, dates, capacity, budget, distance, entire-place availability and amenities such as kitchen, parking, lift and air conditioning. Dedicated indexable landing pages may include `/accommodation`, `/accommodation/apartments`, `/accommodation/1-bedroom-apartments`, `/accommodation/2-bedroom-apartments` and approved location or amenity combinations. Each approved property must have a stable detail URL, and every indexable filter page must contain distinct, useful content rather than generated keyword variations.

### Technical SEO Requirements

- Server-render or prerender meaningful public HTML for service, category, property, room, apartment, blog, vlog and landing pages.
- Use stable, readable URLs and real HTML links. Do not depend on URL fragments or client-side state for indexable content.
- Provide unique page titles, meta descriptions, canonical URLs, headings, image alt text and social-sharing metadata.
- Return correct HTTP status codes, including redirects for moved URLs, `404` or `410` for removed content, and authorization responses for private areas; avoid soft-404 pages.
- Generate XML sitemap indexes and separate sitemaps where useful for properties, stay units, services, blogs, vlogs and images; update them automatically after publication, approval, URL change or removal.
- Maintain deliberate `robots.txt`, meta-robots and `X-Robots-Tag` rules. Customer, vendor, administration, preview, internal search and secure booking pages must not be indexed.
- Prevent duplicate content from filters, sorting, pagination, tracking parameters, alternate spellings and multilingual URLs through canonical, redirect and indexing rules.
- Implement redirect history so an approved slug change preserves the old URL with a permanent redirect.
- Use breadcrumb navigation and contextual internal links among services, properties, stay units, articles, vlogs and location pages.
- Publish responsive images with explicit dimensions, modern formats, lazy loading below the fold and appropriate image sitemaps while preserving crawlable primary content.
- Establish performance budgets and monitor Core Web Vitals, server response time, rendering errors and crawl failures.
- Provide Open Graph and supported social-card metadata using approved titles, descriptions and images.
- Include language and regional alternates only after multilingual content is approved; generate correct `hreflang` relationships and self-references.
- Verify the preferred HTTPS host and redirect all alternate protocol, `www` and hostname variants consistently.

### Structured Data Policy

- Generate JSON-LD only from approved, visible database content.
- Use applicable types such as `Organization`, `WebSite`, `BreadcrumbList`, `Article` or `BlogPosting`, `VideoObject`, and accurate lodging or local-business types.
- Apartment and full-home pages may use `VacationRental` with contained `Accommodation` details only when the listing satisfies current search-engine eligibility, image and data requirements.
- Structured data for properties and stay units must use stable identifiers and may include verified address, coordinates, occupancy, bedrooms, bathrooms, beds, amenities, check-in/out times and images.
- Ratings, reviews, prices, availability and `instantBookable` must never be marked up unless they are real, current, visible to users and supported by the product workflow.
- Validate structured data during development and deployment, monitor search-platform reports, and remove or correct invalid markup promptly.
- Structured data improves machine understanding but must never be presented as a guarantee of ranking, indexing or rich-result display.

### SEO Content Governance and Measurement

- Optimize for conventional search and AI-assisted discovery using clear factual answers, consistent entities, source attribution and visible supporting content; do not claim special AI indexing or guaranteed placement.
- Maintain verified local-business names, addresses, phone numbers, coordinates, service areas, opening or support hours and map links consistently across approved listings and owner-controlled business profiles.
- Support search-intent research, content briefs, author and reviewer attribution, factual sources, revision history and last-reviewed dates.
- Require owner verification and an expiry or revalidation process for prices, distances, amenities, availability, offers, business registrations and service claims.
- Avoid keyword stuffing, doorway pages, copied supplier descriptions, thin AI-generated pages and unsupported superlatives such as “best,” “cheapest,” “guaranteed” or “instant.”
- Treat AI-generated text, transcripts, translations, metadata and image descriptions as drafts requiring permission-based human review.
- Give vlogs crawlable titles, descriptions, thumbnails, upload dates, durations, captions and transcripts; use stable watch pages, `VideoObject` where accurate, and video sitemap entries where supported.
- Preserve image provenance, usage rights, descriptive filenames and alt text; do not publish vendor or customer media without the required permission.
- Provide moderation and verified-booking rules before publishing customer reviews or user-generated media.
- Provide RSS or Atom discovery feeds for published blog and vlog content when useful.
- Integrate Google Search Console, relevant webmaster tools and privacy-compliant analytics; monitor indexing, structured-data validity, impressions, clicks, landing-page engagement, WhatsApp/call enquiries, booking requests and confirmed conversions.
- Add campaign and referral attribution without exposing private customer data or allowing tracking parameters to create duplicate indexable URLs.

### Required Access Levels

| Role | Blog/Vlog Access |
|---|---|
| Contributor | Use permitted AI assistance; create and edit owned drafts; upload permitted media; submit for review |
| Reviewer | Review assigned submissions; request changes; approve or reject content, but not publish unless separately permitted |
| SEO Editor | Manage titles, slugs, metadata, canonical URLs, indexing and internal linking; edit assigned or all content based on permission |
| Publisher | Publish approved content and approved social posts; schedule and unpublish content |
| Trusted Publisher | Personally verify and publish directly without a separate reviewer when explicitly granted direct-publish permission |
| Administrator | Manage content permissions, approvers, categories and publication settings; full audit visibility |
| AI service identity | Generate suggestions and drafts only; never approve, publish, assign permissions or send customer-facing messages |

A contributor must not be able to approve or publish their own restricted content unless explicitly granted the relevant permission. Self-approval and direct publishing are separate privileges. Permission checks must be enforced by the server, not only hidden in the interface, and permission revocation must take effect immediately.

### Content Operations

- Separate approval queues for blogs and vlogs
- Mobile-responsive creation, editing and preview workflows
- Rich text and video metadata management
- Featured images and thumbnails with alt text
- Categories, tags, author attribution and editorial provenance
- Draft, submitted, review, approved, scheduled and published states
- Version history and audit records
- Slug and canonical conflict prevention
- Automatic sitemap updates and stable public URLs
- Technical controls for canonical URLs, redirects, robots directives, structured data, status codes and duplicate-content prevention
- SEO fields and preview support for accommodation properties, rooms, apartments, service pages, blogs and vlogs
- Moderation before customer-submitted content is published
- Analytics integration for search impressions, referral traffic and conversions
- Reminders and escalation for pending approvals
- AI-assisted drafts, captions, summaries, transcripts, translations and reply suggestions
- Permission-controlled preparation, approval, scheduling and publishing of social-media content
- Audit history identifying AI-generated content and every human review or publishing action

This SEO and content capability should be included as a first-class product pillar from the foundation milestone, with public rendering and CMS publishing implemented as an independent vertical slice.

## CMS Workflow

The responsive CMS must support mobile editorial workflows:

```text
Draft
  -> Submitted
  -> Review
  -> Approved
      -> Published
      -> Scheduled -> Published

Review may result in:
  - Approved
  - Changes Requested -> Draft
  - Rejected

A trusted publisher may use:
  Draft -> Human Verification -> Published or Scheduled
```

Every publication must be versioned and audited. AI-generated content follows the same review rules as human-authored content. The AI service may generate suggestions but must never approve, publish or send them.

Human approval is controlled by profile permissions:

- A contributor or editor with `Content.Submit` sends content to a reviewer.
- A reviewer with `Content.Approve` may approve, reject or request changes but may not publish unless separately granted publishing permission.
- A publisher with `Content.PublishApproved` may publish or schedule approved content.
- A trusted publisher with `Content.PublishDirect` may personally verify and publish without a separate reviewer.
- A user may not approve their own submission unless explicitly granted `Content.ApproveOwn`.
- Any material edit after approval invalidates that approval and returns the content to review.
- Blogs, vlogs, scheduled publications, social posts and AI-assisted customer replies use the same server-enforced permission model.

Approval notifications are configurable. Proposed defaults are an immediate notification, reminders after 30 minutes and 2 hours, escalation after 4 hours to a backup approver and after 8 hours to the SEO manager.

## Core Permission Areas

| Permission | Behavior |
|---|---|
| `Content.Create` / `Content.EditOwn` | Create drafts and edit owned blog, vlog or social content |
| `Content.EditAll` / `Content.ManageSEO` | Edit permitted or assigned content and SEO fields |
| `Content.Submit` | Submit content to the review queue |
| `Content.Approve` | Approve, reject or request changes |
| `Content.ApproveOwn` | Exceptional permission to approve one's own submission; separately granted and audited |
| `Content.PublishApproved` | Publish or schedule content that has completed approval |
| `Content.PublishDirect` | Personally verify and publish without a separate reviewer |
| `Content.Schedule` / `Content.Unpublish` | Schedule or remove published content |
| `Content.ManagePermissions` | Admin-only permission management with audit logging |
| `AI.Generate` | Generate drafts or suggestions; never grants approval or publishing authority |
| `Social.Publish` | Publish approved content through a configured social-media integration |
| `Social.Reply` | Send an approved AI-assisted or human-authored customer reply |

## AI-Assisted Social Media

AI support may help authorized users draft posts, captions, hashtags, summaries, translations, vlog transcripts, blog adaptations, enquiry classifications and suggested replies. Social integrations may connect approved channels such as WhatsApp, Instagram, Facebook or YouTube after their providers, APIs and commercial requirements are confirmed.

AI output is always treated as an untrusted draft. A permitted human must verify factual accuracy, customer data, partner claims, pricing, availability and tone before publication or sending. Initial releases must not autonomously publish content, reply to customers, change bookings, take payments or make binding commitments.

Each AI or social action must record the initiating user, model or provider where applicable, input provenance, generated output, human reviewer, final action, destination channel and timestamp. Customer and booking data sent to an AI or social provider must be minimized and handled according to the approved privacy and retention policy.

## Critical Booking Rules

- Room, apartment and other accommodation inventory holds and confirmed bookings require transaction-safe concurrency controls.
- Accommodation bookings must clearly identify the property and stay-unit type and support pay-at-property settlement without coupling confirmation to online payment.
- Wedding hall reservations must prevent overlapping confirmed slots.
- Flower orders and custom quotes must remain under Ambadi Flowers’ operational control.
- Vinayaka Tours handles transport quotations and assigns trips after customer acceptance.
- Bridal makeup bookings must identify the selected package, artist or studio, appointment schedule, venue and agreed add-ons.
- Photography bookings must identify the event schedule, coverage package, crew requirements and agreed deliverables.
- Catering quotations and bookings must identify the approved menu or package, estimated guest count, dietary requirements, service schedule and venue.
- Payment state and booking state must remain independent.
- Guest booking details require OTP or secure-link verification.
- Vendor APIs must enforce organization/tenant scope on every query and command.
- Admin approvals, cancellations, refunds, price changes and publishing actions require audit logs.

## Delivery Milestones

1. **M0 — Foundation:** repository structure, standards, CI, environment configuration, architecture decisions, early mobile proof of concept, AI/social integration design and baseline tests.
2. **M1 — Identity and catalog:** authentication, permissions, vendor approval, listing moderation, property and stay-unit modeling, apartment support, media upload and public category pages.
3. **M2 — SEO/CMS:** mobile editor, publishing permissions, approval queue, reminders, technical SEO controls, structured data, sitemaps, property/unit landing pages, article pages and search-performance monitoring.
4. **M3 — Booking workflows:** accommodation and hall paths, flower orders/quotes, transport quotation flow, bridal makeup appointments, photography bookings and catering quotations/bookings.
5. **M4 — Operations** covers staff follow-up, reporting and support.
6. **M5 — Mobile apps:** production MAUI customer app, account and booking history, content consumption, mobile blog/vlog workflows and app-store readiness.
7. **M6 — Launch hardening:** performance, accessibility, security, backup/restore, SEO validation, UAT and rollout.

For the initial launch, apply the [staff-only scope](#phase-1--staff-only-operations) across these milestones. Staff record enquiries and quotations on behalf of customers.

## Required Deliverables Before Feature Implementation

The first coding-agent phase should produce:

1. Module dependency map
2. Read-only database assessment, data dictionary, reconciled ERD and EF Core integration plan
3. Role and permission matrix
4. API contract outline
5. SEO/CMS rendering and publishing design
6. Prioritized milestone backlog with acceptance tests
7. List of blocking decisions

No business module should be implemented before this foundation plan is reviewed.

## Blocking Decisions

The following are unresolved and must be confirmed rather than inferred:

- Flower, transport, bridal makeup, photography and catering provider commercial terms
- Actual catalogs and prices
- Commission or subscription model
- Refund and cancellation policies
- Customer support ownership
- Initial languages
- Location expansion scope
- Notification provider
- Hosting capacity and deployment details
- AI model/provider, data-processing terms and retention policy
- Initial social-media channels, API access and account ownership
- Mobile store accounts
- Verified production vendor listings
- VPS capacity and the inventory of existing host services

## Engineering Guardrails

- Do not invent partner prices, vehicles, inventory, commission rates, legal terms or live listings.
- Use clearly labeled fixtures only in development and test environments.
- Keep secrets outside source control.
- Separate staging and production configuration.
- Add tests for room and apartment double-booking races, tenant/vendor isolation, permission bypass, notification deduplication, slug and canonical collisions, redirect preservation, sitemap inclusion, structured-data validity, robots/indexing rules and scheduled publishing.
- Add structured logging, health checks, backups and restore tests.
- Work in small vertical slices containing any approved migrations, domain logic, API, authorization, UI, tests and documentation.

## Repository Status

The .NET 10 solution includes an ASP.NET Core API, a Blazor web project, domain and application projects, infrastructure with `FoundationDbContext`, and architecture tests. The [database handover](#postgresql-database-handover) describes the existing PostgreSQL schema. The EF Core model maps all 120 tables. The baseline has only been tested locally. Application workflows and production migration history remain pending.

## Domain Status

- **Production domain:** `guruvayurevents.com`
- **Registration:** Purchased and active in the project owner's GoDaddy account
- **DNS:** Remains managed through GoDaddy and must not be pointed to production until the Contabo VPS public IP and deployment configuration are confirmed
- **Canonical host:** Use `https://guruvayurevents.com`; redirect `https://www.guruvayurevents.com` to the canonical host after deployment

## Project References

- `Guruvayur_Events_AI_Development_Handoff.docx` — historical planning reference; this README takes precedence
- [`docs/architecture/initial-erd.md`](docs/architecture/initial-erd.md) — proposed Phase 1 entity-relationship draft for foundation review
- `guruvayurevents.com` — confirmed purchased production domain; managed through GoDaddy
- Ambadi Flowers — platform owner
- Vinayaka Tours — transportation business under the same owner
- Nexovant Solutions — technology development partner

## Development Setup

The foundation targets **.NET 10 LTS**, PostgreSQL 18 and Docker Compose.

### Repository structure

```text
src/
  GuruvayurEvents.Domain/          Enterprise rules with no infrastructure dependencies
  GuruvayurEvents.Application/     Use cases and module contracts
  GuruvayurEvents.Infrastructure/  PostgreSQL and external adapters
  GuruvayurEvents.Api/             Versioned HTTP API
  GuruvayurEvents.Web/             Server-rendered Blazor web application
tests/
  GuruvayurEvents.ArchitectureTests/
deploy/nginx/                      Production reverse-proxy template
```

### Local customer and staff demo

Choose one storage mode from the repository root and visit [the customer storefront](http://127.0.0.1:5100/).

For the [PostgreSQL development working copy](docs/database/development.md), use the configured Mac and keep the launcher running.

```bash
dotnet build src/GuruvayurEvents.Web -c Release
./scripts/local-postgres.sh
```

For offline use, start the JSON demo below. The file paths in this section apply to offline storage. The two modes have separate records and do not sync. The private owner shortcut works in both modes.

```bash
dotnet run --project src/GuruvayurEvents.Web --launch-profile LocalDemo
```

Customers can browse seven services, check room availability and submit requests. Public listings omit private booking and payment records. The server selects room rates and fixed catalogue prices. Staff or the assigned external vendor offer prices for custom requests.

Open a property from [Accommodation](http://127.0.0.1:5100/services/stays) to compare rooms for a date range and guest count. Photos, capacity, amenities and temple distances are illustrative. The map links to the temple area. Staff confirm cancellation terms. **Book now** opens checkout for review. **Add to booking** lets guests combine stays, fixed-price flowers, trips and quote requests across the seven services. The [basket](http://127.0.0.1:5100/booking) totals priced items separately from quotation requests. It is private to the browser and expires after two hours of inactivity or a server restart.

Submitting checks room rates, availability and provider approval under the demo store lock before saving all items together. Pending requests do not hold inventory. Save the shared reference from the receipt. Staff can filter Bookings or Payments by reference and handle each item separately. Production checkout remains pending.

[Ambadi Flowermart](http://127.0.0.1:5100/services/flowers) offers 56 sample listings across eight categories. The catalogue uses illustrative photos, including AI-generated examples. **Book Now** opens basket review with a sample unit price multiplied by quantity. **Request Quotation** adds an unpriced item for review and submission. A budget is optional and does not set the price.

For [wedding decorations](http://127.0.0.1:5100/services/flowers?category=weddings) and other installations, select a design, event date, ready time in India (IST) and venue. Physical products support pickup or delivery. Use fictional locations and messages. Staff confirm availability. A requested time does not reserve a slot.

Staff can filter the [flower schedule](http://127.0.0.1:5100/admin/flowers#requests) by date and fulfilment method, then track preparation through collection, delivery or completed on-site setup. Older requests without scheduling details remain in the unfiltered list.

[Vinayaka Tours](http://127.0.0.1:5100/services/tours) offers 16 illustrative trips across eight categories. Search by destination or vehicle, or browse [Sightseeing Packages](http://127.0.0.1:5100/services/tours?category=sightseeing). Times use IST. The photos, fixed fares per vehicle, journey durations and capacity limits are examples. Enter fictional pickup and drop-off locations. Packages cover transport only.

In the [trip schedule](http://127.0.0.1:5100/admin/tours#requests), assign an active vehicle of the requested class and an available driver. Enter a fare for unpriced trips. Confirmation checks for overlapping assignments across the full scheduled journey. There is no travel buffer between trips. Mark trips started and completed independently of payment. Use the roster to add, pause or resume vehicles and drivers. Legacy free-text requests do not reserve either.

#### Customer accounts and guest access in the local demo

Open [My bookings](http://127.0.0.1:5100/account) to create an optional customer account or sign in. Use a fictional username and a unique demo password. A signed-in checkout saves all line items under one reference in your account. Staff and vendor logins are separate. Customer sessions last up to eight hours. Sign out before sharing a browser.

- **Guest checkout** requires a fictional email for replacement codes. Keep the receipt reference and private eight-digit code. Choose **Use code and view booking** on the receipt or enter both under [Find my booking](http://127.0.0.1:5100/account#find). Each code expires after ten minutes, five incorrect attempts, successful use or a restart. Guest access lasts up to an hour for one booking.
- **Replacement codes** require the original reference and email. The demo writes only the latest replacement to the private local file `src/GuruvayurEvents.Web/artifacts/guest-inbox.txt`. No email or SMS is sent. A new code replaces the previous one. To save a guest booking permanently to a demo account, sign into the account and verify the guest reference with a fresh code. Once linked, only that account can retrieve it.
- **Quotes** for unpriced items in new local basket submissions must be accepted in My bookings before staff or the assigned vendor can confirm. Accepting a quote leaves the item pending. Declining cancels only that item. Older and staff-entered enquiries retain their original handling.
- **Cancellation requests** apply to unpaid, upcoming items before the applicable fulfilment cutoff. In [Bookings](http://127.0.0.1:5100/admin/bookings?filter=cancellation), authorized staff approve the cancellation or keep the booking. Confirmed inventory stays reserved until approval. Payment recording and fulfilment are blocked during review. Paid bookings and refunds require separate handling.
- **Data** stays on this machine. Resetting the demo removes customer accounts and booking history. Existing records without ownership data cannot be claimed using just a name or reference. Hosted preview and production do not enable these account routes. Production identity, verified contact delivery, account recovery, refund rules and database integration remain pending.

#### Staff administration in the local demo

Open the private file `src/GuruvayurEvents.Web/artifacts/staff.html` on the Mac and choose **Open staff dashboard**. In [Staff & permissions](http://127.0.0.1:5100/admin/staff), create the Super Admin login first. Choose a unique password of 12–256 characters and store it privately. There is no automated owner password recovery. Setup ends shortcut access for that storage mode, including existing shortcut sessions. Sign in at [Staff access](http://127.0.0.1:5100/staff-access) to create staff accounts.

| Access | Allowed work |
|---|---|
| Super Admin | All operations, staff management, activity log and demo reset |
| Manager | All seven services, bookings, vendor approval, rooms, pricing and fleet |
| Booking Staff | Customer details on enquiries, quotes, bookings, cancellations and service progress |
| Accountant | Review confirmed bookings and record full payments |

Existing Operations and Finance logins retain their privileges as Manager and Accountant. Existing Flowers and Transport logins keep their limited access until reassigned. New staff can only be assigned one of the three non-owner roles.

Named staff sessions last up to eight hours. Staff can change their own password under **My account**. The owner can change a role, reset a password, suspend or reactivate a login. Each change invalidates prior sessions on the next request. The server checks access before showing pages and before accepting changes, including which service owns a booking.

In PostgreSQL mode, [staff identity and history](docs/database/development.md#staff-identity-on-the-development-vps) use the development identity and audit tables. Offline, staff profiles, password hashes and the last 500 events persist separately in `src/GuruvayurEvents.Web/artifacts/local-demo.staff.json`. The owner sees the latest 50 entries for staff sign-ins, account changes and successful administrative actions. Demo reset replaces business data and keeps staff access. Production identity, organization membership and durable audit storage remain pending.

The LocalDemo profile binds to IPv4 loopback on port 5100 and requires Development and `LocalDemo:Enabled=true`. Unsigned dashboard visits show the staff access screen. Unsigned staff actions return 404. The hosted preview keeps its configured administrator login. Production and the Web profile disable the demo.

#### Staff vendor management in PostgreSQL mode

Super Admin and Manager can use the [vendor directory](http://127.0.0.1:5100/admin/vendors) without vendor accounts. See the [database workflow](docs/database/development.md#staff-vendor-directory) for status changes, booking assignments and offline-only actions.

#### External vendor portal in the offline demo

Open the [vendor portal](http://127.0.0.1:5100/vendor) from the website footer or sign-in screen. Use fictional businesses and a unique demo password. Registration covers accommodation, wedding halls, bridal makeup, photography and catering. Ambadi Flowers and Vinayaka Tours remain staff-operated.

1. Register a business with an email and login. A pending vendor can update contact details and submit a listing. Existing businesses need the owner to use **Issue or replace vendor login** in the [vendor directory](http://127.0.0.1:5100/admin/vendors). This replaces the previous login and invalidates its sessions.
2. Submit a description, prices and an optional JPEG cover up to 512 KB. Use only sample images suitable for publication. Uploaded bytes are preserved, including metadata. The demo supports one portal listing and one login per business. Accommodation listings include one room type and quantity. Staff can manage additional room types. Other categories use the existing sample packages and schedules.
3. The owner or Operations staff approve new businesses and review listings separately. Staff can request changes. A previous published listing stays live until the replacement is approved. Existing staff-created demo listings stay available under their current approval. A changed listing requires customers to review any corresponding draft basket item again.
4. Vendors can close or reopen full dates in India time. Confirmed events and occupied nights prevent closure. Pending requests leave dates open. The portal shows assigned bookings and recorded payments. Vendors can decline a pending request or confirm it with a quote if needed. Staff record settlements. Pausing a business invalidates its sessions and prevents new confirmations.
5. Test with separate browser profiles for two vendors. Vendor sessions last up to eight hours. The server resolves ownership from the signed-in account on every action. The demo uses separate staff and vendor cookies.

Vendor accounts, password hashes, listing images and bookings are in the private `artifacts/local-demo.json` file under the web project. Never share or publish this file. Resetting the demo removes vendor accounts and listings. Staff accounts are stored separately. The hosted preview and production have no vendor portal enabled. Production still needs organization memberships, account verification and recovery, media processing and database-backed authorization.

#### Local service workflows

Use fictional data only. Try registering and approving an accommodation vendor, adding a room type, changing a rate and requesting a stay. Confirming a request checks availability across all nights. Cancelling an unpaid stay frees those nights. The Payments page records full simulated settlement for a confirmed stay. The demo supports one room per stay item and whole-rupee rates. The dashboard shows all seven services. Open a service card to create a request, or filter Bookings and Payments across services. Flowers and tours use their configured in-house operators. Other non-stay requests require an approved vendor from the matching category before confirmation. Their quotes, dates and requirements are demo records. These schedules and service stages use demo data. Existing demo files retain prior records. Resetting the demo replaces local changes with examples for every service.

**Wedding hall demo** — Visit `/services/halls` or `/admin/halls`. Each approved wedding hall vendor represents one venue with illustrative photos, amenities, capacity and fixed rates. Fresh demo data includes an approved Sandalwood Hall. In an existing demo, approve a hall vendor if none are visible. Search by amenity and guest count, then choose a day in the seven-day calendar. Morning (06:00–13:00) and evening (16:00–22:00) can be reserved separately. Full day (06:00–22:00) overlaps both. All times are IST. Pending requests do not hold slots. Staff confirmation rechecks availability, and cancelling an unpaid reservation releases its slot. Older bookings without structured times occupy the full day when confirmed.

**Bridal makeup demo** — Open [Bridal makeup](http://127.0.0.1:5100/services/makeup) and choose a sample package or custom quotation. Select optional saree draping or floral hair styling, choose a date and use **Check availability**. Each approved studio represents one artist. The seven-day calendar shows hourly starts from 04:00 IST, with all work ending by 21:00 IST. Prices and durations include the selected extras. Custom requests require a description and a staff quote. Use fictional venue details. Profiles, portfolios and prices are illustrative.

Staff can create requests and filter the [appointment schedule](http://127.0.0.1:5100/admin/makeup#requests) by artist and date. Confirmation blocks overlapping appointments for the same artist. Pending requests leave times open, and cancelling an unpaid appointment releases its time. Confirmed legacy enquiries without times occupy the full day. The demo assumes no travel buffer. Fresh data includes Malar Bridal Studio. Existing data requires an approved bridal makeup vendor.

**Photography and videography demo** — Open [Photography](http://127.0.0.1:5100/services/photography), select a package, choose the coverage length and date, then check availability. Portrait, wedding photo, wedding video and combined packages show sample deliverables and prices with up to four extra hours. For custom coverage, request 1–12 hours and describe the deliverables for a staff quote. Profiles, portfolio images and rates are illustrative. Use fictional venue details.

The [staff shoot schedule](http://127.0.0.1:5100/admin/photography#requests) supports filters by studio and date. Staff can create requests, confirm coverage and track editing, readiness and delivery independently of payment. Each approved studio has one crew. Starts are hourly from 05:00 IST and coverage must finish by 23:00 IST. There is no travel buffer. Pending requests do not hold times. Confirmation blocks overlaps and legacy bookings with no structured time occupy the whole day. Staff can cancel unpaid shoots before editing. Delivery stages are simulated and no media files are sent. Fresh demo data includes an approved Jasmine Studio. Existing data requires an approved photography vendor.

**Catering demo** — Open [Catering](http://127.0.0.1:5100/services/catering), choose Kerala breakfast, wedding sadya, a celebration buffet or a custom menu, then enter the date and estimated guest count. **Check availability** shows the seven-day calendar and totals per caterer. Choose a meal time, venue and dietary preference. Describe custom menus and any preference marked Other. Staff confirm special requests. Use fictional details. Photos, menus, prices and capacities are illustrative.

The [staff catering schedule](http://127.0.0.1:5100/admin/catering#requests) supports filters by date and caterer. Breakfast runs 07:00–10:00, lunch 11:00–14:00 and dinner 18:00–21:00 IST. Each caterer has a sample limit of 150, 300 or 500 guests per meal. Confirmed orders share that limit. Pending requests leave places available. Legacy confirmed orders without a meal block the whole day. Staff quote custom menus, confirm orders and track preparation, serving and completion separately from payment. Cancelling an unpaid order before preparation releases capacity. Fresh demo data includes Nila Caterers. Existing data requires an approved catering vendor.

Under **Administration → Vendor directory**, staff can filter external businesses by service and status, search by name or contact details, edit profiles and review activity. Approve a pending vendor to make them eligible for assignment. Pause an approved vendor with a reason to hide their listings and block new confirmations until staff resume the vendor. Existing bookings and payments stay intact. Contact details are available to the business and authorized staff. The vendor history is staff-only. Use fictional contact information in this local demo.

Changes persist in `src/GuruvayurEvents.Web/artifacts/local-demo.json`. Use **Reset demo data** on Overview to restore samples. This prototype runs without the API, PostgreSQL or payment providers. It does not create an Identity user. Run `python3 tests/demo/verify.py` after a Release build with port 5100 free to verify the workflow using temporary records.

### Local build

Install the .NET 10 SDK, then run:

```bash
dotnet restore GuruvayurEvents.slnx
dotnet build GuruvayurEvents.slnx --configuration Release --no-restore
dotnet test GuruvayurEvents.slnx --configuration Release --no-build
```

### EF Core verification

After the Release build, install the pinned CLI and run the isolated PostgreSQL checks from the repository root. The script needs PostgreSQL client and server tools and `btree_gist`.

```bash
dotnet tool restore
bash tests/database/verify-ef.sh
```

The script restores the SQL snapshot into a private temporary cluster, tests EF queries, applies the baseline twice and compares schema dumps. It stops the cluster and leaves its printed temporary directory for inspection. The regular test suite skips the PostgreSQL check without `GE_TEST_SOCKET`.

**ExistingSchemaBaseline assumes an already provisioned database.** It cannot initialize an empty database. Review the [integration plan](docs/database/ef-core-integration-plan.md) before any deployment.

### Docker development

A fresh Compose volume may be empty. Confirm the target database before assessing the existing schema. See the [DBeaver connection guide](docs/dbeaver-contabo.md) for the Contabo setup.

If `.env` is missing, copy `.env.example` to `.env` and set the PostgreSQL password. Then run:

```bash
docker compose up --build -d
docker compose ps
```

The web application binds to `127.0.0.1:4100` and the API binds to
`127.0.0.1:4101`. PostgreSQL has no host port. The API exposes liveness at
`/health/live`, database readiness at `/health/ready`, and its development
OpenAPI document at `/openapi/v1.json`.

The production Nginx template is `deploy/nginx/guruvayurevents.conf`. Do not
enable its TLS server blocks until the Let's Encrypt certificate exists. VPS
capacity, occupied ports, existing Nginx sites, firewall rules and backup storage
must be audited before the first production deployment.

### Live enquiry service

The public site routes through Vercel and Nginx to the [production enquiry service](deploy/enquiries.md).
The [English homepage](https://www.guruvayurevents.com/) and
[Malayalam homepage](https://www.guruvayurevents.com/?lang=ml) link to seven service guides.
Customers can choose options with the [wedding planner](https://www.guruvayurevents.com/plan)
or send requirements directly at [/enquire](https://www.guruvayurevents.com/enquire).
Service photos are illustrative. The team confirms availability and prices separately.
The planner carries option codes into the enquiry form. Only options for submitted
services are added to the message, using the labels in `Demo/Visit.cs`.

Run `python3 tests/demo/customer_site.py --public` for a read-only customer site check.
The public homepage, service guides, About and Contact pages have English and
Malayalam URLs in `deploy/vercel/sitemap.xml`. Keep the public host allowlist in
`vercel.json` aligned with those routes. The origin and all other pages default
to noindex. Check the public response headers after deploying either layer.

Staff [sign in](https://www.guruvayurevents.com/staff-access) and handle follow-up manually.
No payment provider, checkout or account creation is involved.

### Hosted client preview

The Vercel project serves only the files in `deploy/vercel` and forwards application requests to `https://origin.guruvayurevents.com`. Keep that hostname pointed at Contabo. GitHub pushes can update the Vercel routing configuration. The .NET application requires a separate Contabo deployment.

The original preview is separate from the public site. Run the preview from a dedicated directory on the VPS using `docker compose -f compose.preview.yaml up -d --build`. Before the first start, create `preview-data` owned by UID 1654 and seed `preview-data/hosted-demo.json` with a writable copy of `docs/demo/guruvayur-demo.json` owned by the same user. Keep the directory private and preserve it across updates. Supply `PREVIEW_PASSWORD_HASH` in the server's private .env file as an ASP.NET Core Identity password hash generated using `PasswordHasher<string>.HashPassword` for the username `admin`. Keep the password in a private password manager. Use a fresh random value for each rotation and recreate the container.

The hosted mode requires Staging and HostedDemo__Enabled=true. Nginx terminates TLS, sets X-Forwarded-Proto to https and proxies the web routes to 127.0.0.1:4110. Keep the port private. Verify /health/live, /services/stays, /_framework/blazor.web.js and /admin before sharing. The preview uses fictional data, simulated transactions and a single shared staff password. Never use this configuration for real customers.
