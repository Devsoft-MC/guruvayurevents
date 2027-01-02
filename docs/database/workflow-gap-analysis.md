# PostgreSQL integration review

**31 December 2026 · Decision requested before migration design**

Keep the existing 120 tables and EF mappings as the starting point. **Hold production booking writes.** One basket can contain seven items for different suppliers. The schema can represent the basket, but the assignment, status history and cancellation records refer to the whole booking. A vendor cannot safely use that relationship to decide which items it owns. The first write design should establish identity scope, approved listing revisions and item ownership together.

| Question | Finding |
| --- | --- |
| Can the application read the snapshot? | Yes. All five architecture tests passed against a disposable restore, including the PostgreSQL mapping test. |
| Can we verify the live schema today? | Yes. The [recovery assessment](recovery-report.md) matched the reviewed schema. All public tables were empty and EF migration history was absent. |
| Can we start engineering work? | Yes. Review the [permission matrix and integration stages](integration-roadmap.md), resolve the decisions below and prepare read-only API projections on a restored copy. |
| Can the JSON data become production seed data? | No. The demo contains illustrative identities, prices, orders, inventory and media. Provision verified business data separately. |

## Evidence and limits

- The [Phase 0 report](validation-report.md) recorded **120 tables, 947 columns, 172 foreign keys and 23 accommodation tables** on PostgreSQL 18.7. All tables were empty on 30 December. The handover's twelve business modules cannot be reconstructed reliably from a single public schema. The [coverage register](table-coverage.md) assigns every table once for this review.
- At **12:16 UTC on 31 December**, the Contabo project database container was stopped, with exit code 255 and a finish time of 30 December 09:52 UTC. The API pointed to the Compose database host. Its local health checks returned HTTP 200 for liveness and HTTP 503 for readiness. [Readiness](../../src/GuruvayurEvents.Api/Health/DatabaseHealthCheck.cs) checks database connectivity. The subsequent [recovery](recovery-report.md) restored readiness at 12:23 UTC. The initial interruption remains unexplained.
- The local [schema export](schema.sql) was restored on PostgreSQL **17.9**. Its SHA-256 is `bd2e64afdbbf3b62310ab8c75566e8ac76fc250da6d926b8138d2e74e5c231ea`. EF matched the restored tables, columns and foreign keys. Two local baseline passes left one history row and unchanged application schema. Missing inventory dates rolled back. The competing reservation lost as expected. These results cover the snapshot only. Repeat on PostgreSQL 18 with representative fixtures.
- [API startup](../../src/GuruvayurEvents.Api/Program.cs) exposes status and health endpoints. [Web startup](../../src/GuruvayurEvents.Web/Program.cs) uses the file-based demo. The domain and application projects currently contain assembly markers. EF entity coverage alone supplies no workflow, authorization or transaction boundary.

## What the database actually enforces

The [workflow probes](../../tests/database/assess-workflows.sh) ran in a new socket-only database. Each G case is a state the current schema **accepted**. A future fix should deliberately change its test expectation. The probes exercise SQL constraints directly, independently of existing demo checks.

| Probe | Result on the restore | Proposed control |
| --- | --- | --- |
| G1 | Same role assigned twice to one identity | Unique grant within scope, plus uniqueness on role/permission pairs. |
| G2 | Two bookings without references and a parentless item | Require a unique reference and parent for submitted records. Resolve legacy rows first. |
| G3 | Two units at 100 with a line total of 1 | Recompute using an approved price and explicit adjustments. Define rounding before enforcing arithmetic. |
| G4 | Payment and allocation for booking B referencing an item of A | Require a consistent booking path through the payment and item. Use composite references or remove redundant ownership from the write contract. |
| G5 | Allocations exceeded the payment | Serialize allocation and refund posting on the payment row. Check currency, positive amounts and aggregate balance. |
| G6 | Morning and full-day schedules for one venue space overlapped | Attach a timed reservation to a booking item. Exclude overlapping active reservations for the same space. |
| G7 | A room type belonging to A appeared in B's nightly inventory | Use the existing room type property pair as a composite reference and validate allocations across parents. |
| G8 | An overlapping physical unit allocation passed with null status and quantity | Require state and quantity. Validate the allocation against the stay dates and property. |
| C1 | An email-only stay guest was rejected | Both `accommodation_guest.mobile_number` and `accommodation_booking_request.customer_mobile` are required. Decide whether to collect an operational phone number or review nullability. SMS verification is a separate decision. |
| C2 | A Held allocation overlapping a Confirmed physical unit was rejected | Preserve the GiST exclusion and half-open date intervals. Test adjacent, cancelled, released and concurrently modified dates. |

## Shared workflows and proposed changes

All names below are design proposals. Review existing data and constraints before deciding C# types, DDL or backfills. Preserve public-schema bigint keys. The [initial ERD](../architecture/initial-erd.md) describes logical responsibilities. Its UUID and per-module schema conventions conflict with the deployed baseline.

| Workflow | Reuse | Gap and minimum proposal |
| --- | --- | --- |
| Staff login and revocation | `identity_users`, roles, permissions, claims, sessions, login history and security events | The demo uses usernames. The user table has nullable unique email, no username or normalized login key, and no verification, lockout or concurrency stamps. Decide login identifier. Map reviewed Identity stores, enforce unique normalized identifiers and rotate or revoke sessions on security changes. Never seed the local owner shortcut. |
| Vendor isolation and in-house staff | `vendors.owner_user_id`, `identity_user_roles`, `vendor_status_history`, `vendor_verification` | A single owner and global role links cannot express organization membership. Add membership with user, vendor, active period, role and revocation. Bind flower and transport rights to separate stable operation IDs. Keep shared owner oversight. The snapshot has no row security policies enforcing this. |
| Listing review and pricing | `vendor_service_offerings`, `services`, `service_variants`, `service_packages`, `service_package_items`, `service_pricing`, `service_media` | An active offering has no revision or independent review. Price and media are service-scoped. Add immutable offering revisions, price rows keyed by revision and option, controlled media references, reviewer decisions and an active revision pointer. Approve only the reviewed version. Keep prior terms on submitted items. |
| Guest and customer history | `customers.user_id`, `customer_contacts`, `bookings.customer_id`, `identity_user_sessions` | Keep guest profiles independent of login. Add a scoped booking grant with purpose, destination reference, protected verifier, expiry, attempt count, consumption and revocation. Verify and consume atomically. Link exactly one booking after verification. Do not attach unrelated bookings by changing a shared guest profile. |
| Checkout and item ownership | `bookings`, `booking_items`, `booking_assignments`, `booking_status_history` | Add an item reference, state, offering revision, supplier or operating scope, currency, version and accepted terms. Constrain the provider to that offering. Add item transition history. Keep public reference unique, derive header status, and persist a scoped idempotency key for checkout retries. Preserve item descriptions in `details` JSONB. Keep capacity, ownership and money queryable. |
| Quote and cancellation decisions | `booking_requests`, `booking_cancellations`, `booking_confirmations`, stay policies | Current links are booking-wide. Add item quote versions with amount, currency, terms, state, expiry and responding actor. Record an item cancellation request, reason, decision and actors. Limit to one open review per item. Block payment and fulfilment changes during review. Declining an offer affects that item only. |
| Payments and reconciliation | `payment_records`, `payment_allocations`, `refunds`, `financial_transactions`, `vendor_settlements`, stay payment bridge | Allocation identifiers and amount accept null. Require consistent parents, recorder, method, currency, evidence where applicable and a unique posting key. Derive item balances from allocations and refunds. Count a linked stay payment once. Define settlement-to-item reconciliation before enabling payouts. |
| Audit and delivery | `audit_logs`, `communication_logs`, notifications, recipients, delivery history and jobs | Define append-only actor and scope history, redaction, deduplicated sends and retry keys. Record an outbox event with the business transaction. Keep tokens, password material and guest documents out of logs. Email is the proposed first channel. SMS remains deferred. |

### One basket across seven service types

Each row below depends on a durable booking item, its supplier scope and an immutable price snapshot. The [demo models](../../src/GuruvayurEvents.Web/Demo/) are behavioral examples. The shared [data dictionary](data-dictionary.md) defines current physical columns.

| Service | Existing support | Missing state and confirmation rule |
| --- | --- | --- |
| Accommodation | Properties, room types, units, guests, pricing, availability, policies, bookings and allocations | Require a matching booking item on confirmation. Decide pool versus physical unit per inventory source. Lock nights in order, reserve all nights in one transaction and record a unique allocation operation. A repeated cancellation must release only once. Check property/room agreement across inventory, prices and bookings. |
| Wedding halls | `event_venues`, `event_venue_spaces`, `event_schedules` | Record the selected space, guest count, start/end, accepted rate and reservation state. Enforce capacity and time conflicts per physical space. Full day must conflict with both halves. Generic event schedules alone do not reserve a hall. |
| Ambadi Flowers | Service variants, package items and prices | Add order detail for variant, quantity, method, destination, ready time, setup requirements and preparation stage. Distinguish a requested time from reserved delivery capacity. Restrict fulfilment to the flower operation. |
| Vinayaka Tours | Services, packages, event assignments | Add trip details, route, vehicle class, baggage, party size, time window, driver and vehicle roster, assignments and completion. Accept the fare first. Reserve vehicle and driver together with separate overlap rules. Decide travel buffers. |
| Bridal makeup | Vendor offerings, variants, pricing and date availability | Add artist resource, ordered add-ons, duration and appointment with venue and times. Prevent concurrent use of the same artist. A studio may eventually operate multiple artists. |
| Photography and videography | Offerings, packages, service media and generic schedules | Add crew, coverage interval, extra hours, contracted deliverables and production stages. Reserve each assigned resource. Keep editing and delivery separate from payment status. |
| Catering | Offerings, package items, date-level availability | Add meal window, venue, guest count, dietary notes, unit price, capacity and fulfilment state. Lock the caterer/date/meal capacity row, then check combined confirmed demand. A concurrent 160 + 150 booking pair must not exceed 300 places. |

**Calendar boundary.** Vendor closures belong in `vendor_availability` with one effective record per vendor and business date. Serialize closures and reservations on the same calendar keys. An active reservation prevents a conflicting closure. Store business dates consistently, interpret service windows in Asia/Kolkata, and use instants for timed commitments. Confirm the meaning of existing zone-less timestamps before conversion.

**Money boundary.** Preserve existing numeric precision. Some stay amounts use `numeric(12,2)` and shared money fields use `numeric(18,2)`. Use decimals throughout. A quote waiting for a price, a genuinely free item and an unpaid confirmed invoice are three different states.

## Decisions for the owner

1. **Login and guest contact.** Recommend email and password for customer accounts and a short-lived email link for guests. Decide whether stay guests must provide a phone number for coordination. Keeping the current requirement avoids changing two stay tables. No SMS OTP is required for that option.
2. **Confirmation authority.** The README gives staff initial confirmation authority, while the demo allows assigned vendors to accept pending orders. Recommend staff final confirmation for Phase 1 with vendor responses recorded separately until delegation is approved.
3. **Operational capacity.** Confirm physical units versus pools, independent hall spaces, artist and crew counts, meal capacities, transport buffers and whether flower delivery has a hard capacity. The one-resource demo assumptions and sample rates must not become production defaults.
4. **Financial rules.** Confirm currency, rounding, direct collection evidence, cancellation charges, refund authority, commission and settlement ownership. Defer online gateway selection. Keep paid cancellation and refund automation disabled until policy is approved.
5. **Database operations.** Arrange monitored off-server backups and a least-privilege application role. Recheck the live catalog and row counts before migration.

## Reproduce locally

Run from the repository root after a Release build. The three scripts each create a new socket-only cluster, stop it on exit and print its temporary path. They leave those temporary clusters on disk. Set `DOTNET_ROLL_FORWARD=Major` for the EF script on this machine, which has the .NET 11 runtime.

```sh
DOTNET_ROLL_FORWARD=Major bash tests/database/verify-ef.sh
bash tests/database/restore-and-test.sh
bash tests/database/assess-workflows.sh
```

Use a clean restore for schema comparison. The workflow fixture rolls back its rows but advances identity sequences on its private copy. Never run it on a shared database.
