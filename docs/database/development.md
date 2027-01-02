# Development database · 31 December 2026

The existing Contabo PostgreSQL 18.7 cluster hosts `guruvayurevents_dev`.
Select this database explicitly when inspecting fixtures. Its 120 public tables
came from a schema-only export of `guruvayurevents`. It occupied 13 MB after
import. Production still had 120 empty tables. The databases share disk,
backups and cluster administrators. A physical cluster backup now includes
both databases. A production-only pg_dump excludes development.

Public database access was revoked. The owner `guruvayurevents_dev_owner` has
no login or superuser rights. The local web demo can use the restricted login `ge_local_demo`.

## Running the PostgreSQL demo

Build the web project in Release mode and run [the launcher](../../scripts/local-postgres.sh)
from the repository root. It uses the SSH settings in `.env`, an existing trusted
SSH host and key, and the private `artifacts/ge-dev.pgpass` file (mode 600).
Keep the file out of version control. The launcher forwards 127.0.0.1:15432
and serves the app at http://127.0.0.1:5100/. Ctrl+C closes the app and tunnel.
With the app stopped, `./scripts/local-postgres.sh --check` checks the counts
and rolls back a revision update using psql.

The [one-time setup](../../scripts/local-demo.sql) initialized two JSONB rows in
`local_demo.state`. The business row started with the imported listings and
bookings. The legacy staff row remains empty and unused. Business changes, including
demo customer and vendor hashes and uploaded images, stay in the business row. Use fictional data only.
The app caches state and checks revisions on save. Run one instance and
restart it after external changes. Reset replaces the working business data
with built-in samples. Neither reset nor normal saves update the 120 public
tables for bookings, inventory or vendors. Staff actions are audited separately.
The offline JSON files stay independent.

## Staff identity on the development VPS

After the initial demo setup, an administrator runs [staff-identity.sql](../../scripts/staff-identity.sql)
once in `guruvayurevents_dev`. It requires an empty staff fixture and empty
identity users. Do not replay it on an initialized database. It seeds the four
roles and permission assignments without creating credentials.

The private Mac shortcut leads to initial owner setup only. Account data and
password hashes use `identity_users`. The `local_demo.staff_keys` table maps unique
usernames to user IDs and holds a session version and single-owner marker.
Staff access requires one matching role and the exact reviewed set of grants
in `identity_user_roles`, `identity_roles`, `identity_role_permissions` and
`identity_permissions`. Changes to account status, role or password rotate
the version. The app rechecks it on each admin request. Sessions use signed
application cookies. There is no owner password recovery workflow yet.

`identity_login_history` records accepted and rejected password logins.
`audit_logs` records successful sign-ins, staff changes and admin actions.
Account changes and their audit records share a transaction. Business saves
and their activity records are separate writes. The restricted app login uses
views and functions in `local_demo` without direct identity table update grants.

Run `python3 tests/demo/postgres_staff.py` after a Release build with the launcher
stopped, ports 5100 and 15432 free and PostgreSQL 17+ tools installed. It uses
a disposable local cluster and never needs the VPS password file.

## Fixture mapping

The [importer](../../tests/database/seed-demo.py) checks the exact local file
fingerprint and exports only selected fields. Credentials, contact fields,
staff profiles and images are excluded from the import. The [SQL](../../tests/database/seed-demo.sql)
runs in one transaction and rejects other database names or populated tables.
The source file is private and excluded from version control. To replay on a
fresh schema with the same fixture and an authorized development connection,
use the repository root and explicitly check the target host first.

```sh
set -o pipefail
python3 tests/database/seed-demo.py | psql -X -v ON_ERROR_STOP=1 -d guruvayurevents_dev
```

- 20 vendors have service offerings. Three properties contain 20 room types.
- Each of 21 stays and 120 requests maps to one customer, booking and item.
  Customers are fictional placeholders without login identities. Stay guests
  use non-dialable DEMO identifiers in the required mobile field.
- Original group, date and payment details remain in booking_items.details.
  The 35 paid entries became simulated payment records. No payment was sent.
- All seven service counts matched. Item totals agreed with bookings and all
  assigned vendors offered their assigned service. No inventory holds, guest
  verification or real payment settlement were performed.

## Staff customer directory

Install [staff-customers.sql](../../scripts/staff-customers.sql) once after staff identity.
In PostgreSQL mode, Super Admin, Manager and Booking Staff can open
[Customers](http://127.0.0.1:5100/admin/customers). Search by name, mobile digits
or full email. Use fictional contacts only. Search terms appear in the browser URL.

The directory updates public.customers directly without creating login identities.
A mobile number is required to save. Ten digits default to India (+91). Use a
country code for international numbers. The directory serializes saves, rejects
matching mobile numbers or case-insensitive emails and checks the row version on edit.
These checks apply to directory writes only. Each save records the staff actor and
customer ID in audit_logs in the same transaction.

History reads public.bookings and public.booking_items by customer ID. The original
141 imported customers lack phone and email details. Repeated names are not merged.
Orders entered in the separate business working copy do not appear in this history.

## Staff vendor directory

Install [staff-vendors.sql](../../scripts/staff-vendors.sql) once after staff identity.
The reviewed import has one offering per vendor and matching vendor IDs in the
business working copy. Verify those assumptions before using a different fixture.
In PostgreSQL mode, Super Admin and Manager use [Vendor directory](http://127.0.0.1:5100/admin/vendors)
to register external businesses, edit their primary contact, approve, pause with
a reason and resume. Business names must be unique irrespective of case. A vendor
keeps its original service. Flowers and transportation stay in-house.

The directory reads vendors, primary contacts, offerings and booking assignments
from public tables. Registration starts pending. Pausing preserves approval and
deactivates the business and offering. Decisions record the staff actor in
vendor_status_history, approvals in vendor_verification and changes in audit_logs.
The directory checks revisions on edits. Staff saves commit relational changes
and the ID, name and availability used by the working copy together. Contact details
stay out of that copy. Imported assignments and working-copy counts are separate.

To avoid replacing linked suppliers with sample IDs, demo reset and vendor
self-registration are disabled in PostgreSQL mode. Vendor credentials and
self-service listing review remain available in the isolated offline demo.
Run the disposable PostgreSQL tests described above to verify both directories.

## Enquiry inbox

For development PostgreSQL, install [staff-enquiries.sql](../../scripts/staff-enquiries.sql)
as a database administrator after staff-customers.sql. This adds functions in
local_demo without altering public table definitions. Test with fictional data
using `python3 tests/demo/postgres_staff.py` on a disposable cluster with ports
5100 and 15432 free. Offline and hosted demos use a separate enquiries.json
file alongside their respective demo files. Demo booking reset leaves enquiries intact.

Submit one or more services at `/enquire`. Owners, managers and booking staff
can open `/admin/enquiries`, filter by status, assign a colleague and add notes.
The reference is for manual follow-up. There is no public lookup.
A status change records the outcome of a conversation. Use the separate booking
workflow to reserve inventory.

PostgreSQL stores each submission in public.customer_enquiries with subject
`Web enquiry v1`, no customer account link, and a JSON document in enquiry_text
containing the contact details, requirements and staff-only follow-up history.
Keep this field private. Updates check the row version and record the actor
in audit_logs. The [production enquiry service](../../deploy/enquiries.md) uses its own staff accounts and records changes inside each enquiry.
