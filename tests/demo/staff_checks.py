"""Check each staff role with cookies separate from the local owner."""
import http.cookiejar
from pathlib import Path
import re
import secrets
import urllib.request


def verify_staff(request, owner, root, postgres=False):
    saved = "Saved to the development database" if postgres else "Saved locally"
    password = secrets.token_urlsafe(24)
    changed = secrets.token_urlsafe(24)
    staff = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))

    def submit(browser, page, action, status=200, **fields):
        token = re.search('name="__RequestVerificationToken"[^>]*value="([^"]+)"',
                          request(page, browser=browser))[1]
        fields["__RequestVerificationToken"] = token
        return request(action, status, fields=fields, browser=browser)

    def manage(action, **fields):
        return submit(owner, "/admin/staff", "/admin/staff/" + action, username="demo.user", **fields)

    def login(secret=password):
        return submit(staff, "/staff-access", "/staff-login", username="Demo.User", password=secret)

    def act(action, status=200, **fields):
        return submit(staff, "/admin", "/admin/action/" + action, status, **fields)

    if postgres:
        submit(owner, "/admin/staff", "/admin/action/reset", 403, reset="yes")
    owner_password = secrets.token_urlsafe(24)
    setup = "/admin/staff/setup-owner"
    fields = dict(username="owner.test", password=owner_password)
    assert "do not match" in submit(owner, "/admin/staff", setup, confirm=password, **fields)
    key = re.search('name="key" value="([^"]+)"', (Path(root) / "artifacts/staff.html").read_text())[1]
    other = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    assert "Demo Admin" in request("/demo-staff", fields={"key": key}, browser=other)
    assert "Super Admin login created" in submit(owner, "/admin/staff", setup, confirm=owner_password, **fields)
    assert "Staff access" in request("/admin/staff", browser=other)
    assert "Staff access" in request("/demo-staff", fields={"key": key}, browser=other)
    assert "Super Admin" in submit(owner, "/staff-access", "/staff-login", **fields)
    assert "Set up your Super Admin" not in request("/admin/staff")
    submit(owner, "/admin/staff", setup, 403, confirm=owner_password, **fields)
    submit(owner, "/admin/staff", "/admin/staff/suspend", 403, username="owner.test")
    if not postgres:
        assert owner_password not in (Path(root) / "artifacts/local-demo.staff.json").read_text()

    if postgres:
        submit(owner, "/admin", "/admin/action/reset", 403, reset="yes")
        assert "FIRST-ONLY" in request("/admin/vendors")
        assert "Issue or replace vendor login" not in request("/admin/vendors")

    request("/staff-login", 400, fields={"username": "demo.user"}, browser=staff)
    assert "Could not save" in manage("create", role="Administrator", password=password)
    assert "Use a password" in manage("create", role="Booking Staff", password="short")
    assert saved in manage("create", role="Booking Staff", password=password)
    assert "already exists" in manage("create", role="Manager", password=password)
    assert "Incorrect username" in login(changed)
    assert "Booking Staff" in login()
    if postgres:
        path = "/admin/customers"
        def customer(**values):
            return submit(staff, path, path + "/save", **values)
        first = request(path + "?customer=1", browser=staff)
        assert "FIRST-ONLY" in first and "SECOND-ONLY" not in first
        assert "Check the name" in customer(id=0, name="Test", mobile="bad")
        entry = dict(id=0, name="Example Guest", mobile="98765 43210", email="guest@example.test")
        page = customer(**entry)
        assert saved in page and "No bookings linked" in page
        assert "Example Guest" in request(path + "?search=987654", browser=staff)
        assert "Example Guest" in request(path + "?search=GUEST%40example.test", browser=staff)
        assert "Example Guest" in request(path + "?search=09876543210", browser=staff)
        assert "already uses" in customer(id=0, name="Test", mobile="+91-9876543210")
        assert "already uses" in customer(id=0, name="Test", mobile="9876543211", email="GUEST@example.test")
        revision = re.search('name="revision" value="([^"]+)"', page)[1]
        entry.update(id=3, name="Updated Guest", revision=revision)
        assert saved in customer(**entry)
        assert "record changed" in customer(**entry)
    for section in ("staff", "vendors", "rooms", "payments"):
        request("/admin/" + section, 403, browser=staff)
    for section in ("stays", "flowers", "tours", "catering", "photography", "makeup", "halls"):
        page = request("/admin/" + section, browser=staff)
        assert "/admin/vendors" not in page and "/admin/rooms" not in page and "fleet-add" not in page
    bookings = request("/admin/bookings", browser=staff)
    assert "Guest C" in bookings and "Guest D" in bookings and "Guest A" in bookings
    submit(staff, "/admin", "/admin/staff/role", 403, username="demo.user", role="Manager")
    submit(staff, "/admin", "/admin/staff/setup-owner", 403, username="demo.user", password=changed)
    act("reset", 403, reset="yes")
    act("service-paid", 403, id=1)
    act("approve", 403, id=1)
    act("rate", 403, id=1, rate=3100)
    act("fleet-add", 403, name="Sample driver", kind="Driver")
    assert saved in act("service-confirm", id=1)
    assert saved in manage("suspend")
    request("/admin/action/service-cancel", 404, fields={"id": 2}, browser=staff)
    assert "Incorrect username" in login()
    assert saved in manage("resume")
    assert saved in manage("role", role="Accountant")
    payments = login()
    request("/admin/enquiries", 403, browser=staff)
    submit(staff, "/admin/payments", "/admin/enquiries/update", 403)
    guest = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    assert "Staff access" in request("/admin/enquiries", browser=guest)
    request("/enquire/submit", 400, fields={}, browser=guest)
    enquiry = dict(name="Test Family", phone="+91 99999 12345", details="<script>test</script>")
    submit(guest, "/enquire", "/enquire/submit", 400, **enquiry)
    submit(guest, "/enquire", "/enquire/submit", 400, service="unknown", **enquiry)
    services = ["stays","flowers","tours","halls","catering","makeup","photography"]
    receipt = submit(guest, "/enquire", "/enquire/submit", service=services, **enquiry)
    reference = re.search(r"GE-[A-F0-9]{16}", receipt)[0]
    page = request("/admin/enquiries?stage=New")
    assert reference in page and "&lt;script&gt;" in page and "Test Family" in page
    assert "<option>owner.test</option>" in page and "<option>demo.user</option>" not in page
    update = dict(id=re.search('name="id" value="([0-9]+)"', page)[1],
                  revision=re.search('name="revision" value="([^"]+)"', page)[1],
                  stage="Contacted", assigned="owner.test", note="Call again")
    def follow_up():
        return submit(owner, "/admin/enquiries", "/admin/enquiries/update", **update)
    assert "Follow-up saved" in follow_up()
    assert "Update failed" in follow_up()
    assert reference not in request("/admin/enquiries?stage=New")
    assert "Call again" in request("/admin/enquiries?stage=Contacted")
    assert "Call again" not in request("/enquire?sent=true", browser=guest)
    assert "Record full payment" in payments and "Guest D" in payments and "Station pickup" not in payments
    request("/admin/bookings", 403, browser=staff)
    if postgres:
        request("/admin/vendors", 403, browser=staff)
        request("/admin/customers", 403, browser=staff)
        submit(staff, "/admin/payments", "/admin/customers/save", 403, id=0, name="Test", mobile="9876543211")
    act("service-cancel", 403, id=2)
    assert saved in act("service-paid", id=2)
    assert saved in manage("password", password=changed)
    assert "Staff access" in request("/admin/payments", browser=staff)
    assert "Incorrect username" in login()
    assert saved in manage("role", role="Manager")
    assert "Staff access" in request("/admin/payments", browser=staff)
    overview = login(changed)
    assert "All services" in overview and "Reset demo" not in overview and "/admin/payments" not in overview
    if postgres:
        assert "Updated Guest" in request("/admin/customers", browser=staff)
        def revision():
            page = request("/admin/vendors?search=Sample", browser=staff)
            return re.search('name="revision" value="([^"]+)"', page)[1]
        assert "Could not save" in act("vendor", name="Forbidden", service="Flowers")
        assert saved in act("vendor", name="Sample Inn", service="Accommodation", contact="Reception")
        assert "already exists" in act("vendor", name="sample inn", service="Accommodation")
        old = revision()
        assert saved in act("profile", id=7, revision=old, name="Sample Lodge", email="desk@example.test")
        assert "record changed" in act("approve", id=7, revision=old)
        assert saved in act("approve", id=7, revision=revision())
        assert "Sample Lodge" in request("/admin/rooms", browser=staff)
        assert saved in act("pause", id=7, revision=revision(), reason="Maintenance")
        assert "Sample Lodge" not in request("/admin/rooms", browser=staff)
        assert saved in act("resume", id=7, revision=revision())
        assert "Sample Lodge" in request("/admin/rooms", browser=staff)
    assert "Vendor directory" in request("/admin/vendors", browser=staff)
    request("/admin/staff", 403, browser=staff)
    assert saved in act("fleet-add", name="Sample driver", kind="Driver")
    act("paid", 403, id=1001)
    assert saved in act("rate", id=1, rate=3100)
    assert "incorrect" in submit(staff, "/admin/account", "/admin/staff/change-password",
                                 current=password, password=password)
    assert "Password changed" in submit(staff, "/admin/account", "/admin/staff/change-password",
                                         current=changed, password=password)
    assert "Staff access" in request("/admin", browser=staff)
    assert "All services" in login()
    log = request("/admin/staff")
    assert "Suspended" in log and "Changed password" in log and "service-paid" in log
    if postgres:
        return
    persisted = (Path(root) / "artifacts/local-demo.staff.json").read_text()
    assert password not in persisted + log and changed not in persisted + log
    request("/artifacts/local-demo.staff.json", 404)
