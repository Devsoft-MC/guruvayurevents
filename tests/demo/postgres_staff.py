"""Run against a disposable cluster only. Requires free ports 5100 and 15432."""
import secrets
import re
import subprocess
import tempfile
from pathlib import Path
from demo_server import client, dll, request, server
from staff_checks import verify_staff
from demo_server import sign_in

with tempfile.TemporaryDirectory(dir="/tmp") as tmp:
    root = Path(tmp)
    cluster = root / "pg"
    password = secrets.token_hex(32)
    passfile = root / "passfile"
    passfile.write_text(f"127.0.0.1:15432:guruvayurevents_dev:ge_local_demo:{password}\n")
    passfile.chmod(0o600)
    (root / "appsettings.json").write_bytes((dll.parent / "appsettings.json").read_bytes())
    subprocess.run(["initdb", "-D", cluster, "--auth-local=trust", "--auth-host=scram-sha-256",
                    "-U", "test_admin", "--no-locale", "-E", "UTF8"], check=True, stdout=subprocess.DEVNULL)
    ctl = ["pg_ctl", "-D", cluster]
    subprocess.run(ctl + ["-l", root / "postgres.log", "-o", f"-k {tmp} -h 127.0.0.1 -p 15432", "start"], check=True)
    try:
        def sql(statement, db="guruvayurevents_dev"):
            return subprocess.check_output(["psql", "-XqAt", "-h", tmp, "-p", "15432", "-U", "test_admin",
                "-v", "ON_ERROR_STOP=1", "-d", db], input=statement, text=True).strip()

        sql(f"""CREATE ROLE guruvayurevents_dev_owner;
          CREATE ROLE ge_local_demo LOGIN PASSWORD '{password}';
          CREATE DATABASE guruvayurevents_dev OWNER guruvayurevents_dev_owner;""", "postgres")
        sql("SET ROLE guruvayurevents_dev_owner;\n" + Path("docs/database/schema.sql").read_text())
        sql("""SET ROLE guruvayurevents_dev_owner;
          CREATE SCHEMA local_demo;
          CREATE TABLE local_demo.state(section text PRIMARY KEY,revision bigint DEFAULT 1,payload jsonb);
          INSERT INTO local_demo.state(section,payload) VALUES
          ('staff','{"Accounts":[],"Events":[]}'),('business','{"Vendors":[],"Rooms":[],"Stays":[]}');
          GRANT USAGE ON SCHEMA local_demo TO ge_local_demo;
          GRANT SELECT,UPDATE(payload,revision) ON local_demo.state TO ge_local_demo;""")
        sql(Path("scripts/staff-identity.sql").read_text())
        sql(Path("scripts/staff-customers.sql").read_text())
        sql(Path("scripts/staff-enquiries.sql").read_text())
        sql(Path("scripts/staff-vendors.sql").read_text())
        # Build a matching disposable sample without enabling reset on the connected app.
        with server(tmp, "Development", "true"):
            sign_in(tmp)
            token = re.search('name="__RequestVerificationToken"[^>]*value="([^"]+)"', request("/admin"))[1]
            request("/admin/action/reset", fields=dict(reset="yes", __RequestVerificationToken=token))
        sample = (root / "artifacts/local-demo.json").read_text()
        sql(f"""UPDATE local_demo.state SET payload=$fixture${sample}$fixture$ WHERE section='business';
            INSERT INTO services(service_name) SELECT DISTINCT v->>'Service' FROM local_demo.state,
               jsonb_array_elements(payload->'Vendors') v WHERE section='business';
            INSERT INTO vendors(vendor_name,registration_status,is_active)
               SELECT v->>'Name','Approved',true FROM local_demo.state,jsonb_array_elements(payload->'Vendors') v
               WHERE section='business' ORDER BY (v->>'Id')::int;
            INSERT INTO vendor_service_offerings(vendor_id,service_id,is_active)
               SELECT (v->>'Id')::int,s.id,true FROM local_demo.state,jsonb_array_elements(payload->'Vendors') v,
               services s WHERE section='business' AND s.service_name=v->>'Service';""")
        sql("""INSERT INTO customers(full_name) VALUES ('Same Guest'),('Same Guest');
               INSERT INTO bookings(customer_id,booking_reference,status,total_amount,currency_code)
               VALUES(1,'FIRST-ONLY','Confirmed',1900,'INR'),(2,'SECOND-ONLY','Pending',500,'INR');
               INSERT INTO booking_assignments(booking_id,vendor_id,status) VALUES (1,1,'Confirmed');""")
        with server(tmp, "Development", "true", passfile):
            assert "Staff access" in request("/admin/customers")
            sign_in(tmp)
            verify_staff(request, client, tmp, postgres=True)
        with server(tmp, "Development", "true", passfile):
            assert "Call again" in request("/admin/enquiries?stage=Contacted")
            assert sql("SELECT count(*) FROM customer_enquiries WHERE status='Contacted' AND customer_id IS NULL") == "1"
            assert sql("SELECT count(*) FROM audit_logs WHERE entity_type='customer_enquiry'") == "1"
            assert "demo.user" in request("/admin/staff")
            assert "Updated Guest" in request("/admin/customers?search=updated")
            assert sql("select count(*) from customers where user_id is null") == "3"
            assert sql("select count(*) from audit_logs where action like 'Customer %'") == "2"
            directory = request("/admin/vendors?search=sample")
            assert "Sample Lodge" in directory and "Maintenance" in directory
            assert sql("select count(*) from vendor_status_history where vendor_id=7 and changed_by is not null") == "4"
            assert sql("select count(*) from vendor_verification where vendor_id=7 and reviewed_by is not null") == "1"
            assert sql("select count(*) from vendor_service_offerings where vendor_id=7 and is_active") == "1"
            assert sql("select email from vendor_contacts where vendor_id=7 and is_primary") == "desk@example.test"
            assert sql("select count(*) from vendors where owner_user_id is not null") == "0"
            assert sql("select count(*) from local_demo.state where payload::text like '%desk@example.test%'") == "0"
            sql("DELETE FROM identity_role_permissions WHERE role_id=(SELECT id FROM identity_roles WHERE role_name='Super Admin')")
            assert "Staff access" in request("/admin/staff")
        assert sql("select count(*) from identity_users where password_hash is not null") == "2"
        assert sql("select count(distinct succeeded) from identity_login_history") == "2"
        assert sql("select count(*) from identity_user_roles") == "2"
        assert sql("select revision from local_demo.state where section='staff'") == "1"
        print("PostgreSQL staff identity, permissions, login history and restart checks passed.")
    finally:
        subprocess.run(ctl + ["stop", "-m", "fast"], check=True)
