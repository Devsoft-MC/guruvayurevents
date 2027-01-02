# Production enquiries

On Contabo, the Nginx sites for the main domain and the Vercel origin forward
web requests to 127.0.0.1 port 4120. API routing remains separate. The preview
on 4110 holds fictional data only. Keep its credentials separate.

The active Compose project lives in /opt/guruvayurevents-enquiries. Release 4
adds the bilingual customer guides and enquiry planner to the .NET 10 application.
It uses release 3's database permissions and Compose configuration. To roll back
the website, use the release 3 image with the same Compose file. The release 4
Vercel rules and sitemap are separate from the application image. The prior Compose configuration is in
before-release3. The pre-deployment database dump is under
/var/backups/guruvayurevents/before-operations-20270102074110.dump.
The previous Nginx configurations are in nginx-before. The production database
backup made before provisioning is in /var/backups/guruvayurevents.

## Access and data

The private server file staff.env contains ConnectionStrings__Enquiries and an
Enquiries__Staff__USERNAME entry per authorized inbox user. Values for staff
accounts are ASP.NET Core Identity PasswordHasher hashes. Never put plaintext
passwords in this file. Use a distinct account per operator. To rotate or revoke
access, replace the hash or remove the entry and recreate the container. This
deployment uses container-local data protection keys, so replacement signs
everyone out. There is no public registration or self-service password reset.

The [one-time grants](../scripts/production-enquiries.sql) permit the web role
to read customer_enquiries, insert submissions, update follow-up fields and
use the ID sequence. The app accesses rows with subject Web enquiry v1. Keep
enquiry_text private. It contains contact details and staff history. Submission creates only an enquiry.
The Gmail worker sends an alert. Staff must explicitly create a booking.

## Owner checklist

1. Sign in at /staff-access. Under Staff create a separate username per operator.
   Inbox accounts handle follow-up. Booking accounts also manage customer
   contacts and bookings. Only the configured owner manages vendors and staff.
   A password reset, role change or disabling a login invalidates its old session
   on the next request.
2. Register real suppliers in Vendors. Choose the service, enter the contact
   number with country code and verify the supplier before approval. Pausing
   removes a supplier from new bookings while preserving existing ones.
   Flowers and Tours use the configured in-house names.
3. Search Customers by phone or name before adding a contact. The booking
   history link opens that customer's bookings. Search Bookings by reference,
   provider or service date (YYYY-MM-DD). Update outcomes in Enquiries.

The single web container persists managed accounts and password hashes in
team/team.json under the private Compose directory. Keep the directory owned by
1654:1654, mode 0700. Include it and staff.env in protected server backups
separately from PostgreSQL. Run one writer only. The environment owner is
independent of the team file. The vendor and customer change log in audit_logs
records the operator name and action. The staff file retains current state only.

## Publishing updates

1. Publish src/GuruvayurEvents.Web in Release mode to a fresh publish directory.
   Copy only the publish output and [Dockerfile](enquiries.Dockerfile) into a
   new release directory on the server. Exclude secrets, artifacts and local data.
2. Build the image with a new numeric tag in the guruvayurevents-enquiries
   repository. Check that the app user can read wwwroot/app.css and images.
3. Change RELEASE in the private Compose directory's .env and run
   `docker compose up -d` there using [this service definition](enquiries.compose.yaml).
   For rollback restore the matching Compose file and release tag together.
   After booking conversion begins, avoid older builds that can change enquiry
   status independently of the booking.
4. Run `python3 tests/demo/enquiry_release.py --public --bookings` with the admin password
   supplied on standard input from a private file. This checks assets, routing,
   staff access, rejected requests and logout. The private mode writes a synthetic
   record and is intended for isolated testing only.

## Gmail alerts

The separate EnquiryAlerts worker is active under /opt/guruvayurevents-alerts.
For first-time setup the operator runs scripts/Enable-Gmail-Alerts.command on the
Mac, enters a Google app password privately and confirms the test email.
The setup sends the password over SSH standard input to a file with mode 0600
outside the image. No Gmail password belongs in source control or chat.

After activation it checks every minute for new enquiry IDs. It sends only the
reference and a link to staff sign-in. The worker stores the last processed ID
in state/last-id. Existing enquiries are skipped on first activation. Failed
SMTP deliveries are retried, so an interrupted send can produce a duplicate.
Stopping the alerts Compose project leaves the website and enquiry intake running.

## Staff booking conversion

Release 3 supports conversion from **Confirmed** using **Create booking**.
Staff explicitly select a matching active customer or create a new one.
Matches use the same phone digits, including country code. Verify identity
before linking. Select the provider and service date for every item and
confirm availability manually. The application saves a reference, customer,
items, external vendor assignments and staff history in one transaction.
It does not reserve inventory, collect payment or calculate prices.
Completion and cancellation are final for converted records.

Before rollout, review the additional column grants in
[scripts/enquiry-bookings.sql](../scripts/enquiry-bookings.sql) with the database
owner. Apply that script followed by [operations.sql](../scripts/operations.sql)
on the intended database with the existing enquiry role. The second script
adds missing service names and directory permissions. Release 3 has both.
No schema changes are required. Check the following prerequisites.

- Active service names must match Flowers, Tours, Accommodation, Wedding halls,
  Bridal makeup, Photography and Catering. Verify the configured operator names
  in InHouse__Flowers and InHouse__Transportation. In-house items use these
  names without an external vendor assignment.
- External services require active offerings from active Approved vendors.
  Missing providers prevent submission. No demo data is imported.
- Set Enquiries__Bookings=true and list authorized existing usernames using
  Enquiries__BookingStaff__0, Enquiries__BookingStaff__1 and so on. Only these
  staff can create bookings, update converted enquiries or view daily totals.
  Other inbox staff can read converted bookings. Turning off conversion after
  use makes converted enquiries read-only. Keep the updated build to retain
  this protection.
- Daily totals use the India calendar day of enquiry receipt. Booked totals
  exclude cancellations. Multi-service requests count once overall.

Run `bash tests/demo/booking_release.sh` after restoring dependencies, with
PostgreSQL 17+ tools available and loopback port 4120 free. It creates a
temporary private database, loads the repository schema, tests the restricted
web role and checks the resulting records. No live mail process is involved.
