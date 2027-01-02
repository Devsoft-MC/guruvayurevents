"""Customer history, guest verification, quotations and cancellation review."""
import datetime
import http.cookiejar
from pathlib import Path
import re
import secrets
import urllib.request


def verify_customers(request, post, root):
    def browser():
        return urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))

    def token(page):
        return re.search('name="__RequestVerificationToken"[^>]*value="([^"]+)"', page)[1]

    def account(user, operation, status=200, **fields):
        page = request("/account", browser=user)
        return request("/account/" + operation, status, dict(fields, __RequestVerificationToken=token(page)), browser=user)

    def basket(user, operation, **fields):
        page = request("/services/flowers?product=rose" if operation == "add" else "/booking", browser=user)
        revision = re.search('name="revision" value="([^"]+)"', page)[1]
        return request("/booking/" + operation, fields=dict(fields, revision=revision,
                       __RequestVerificationToken=token(page)), browser=user)

    def reference(page):
        return re.search(r'Booking reference (GE-[A-F0-9]{12})', page)[1]

    post("reset", reset="yes")
    guest, customer, other = browser(), browser(), browser()
    password = secrets.token_urlsafe(24)
    day = datetime.date.today() + datetime.timedelta(days=7)
    stay = dict(service="stays", day=day, departure=day + datetime.timedelta(days=1), adults=2, children=0, id=1)
    meal = dict(service="catering", vendor=6, menu="custom", day=day, guests=60, meal="Lunch",
                venue="Private venue", diet="Vegetarian", details="A custom menu")
    assert "Added to your booking" in basket(guest, "add", **stay)
    assert "Added to your booking" in basket(guest, "add", **meal)
    email = "guest@example.test"
    assert "valid fictional email" in basket(guest, "submit", name="Guest party")
    receipt = basket(guest, "submit", name="Guest party", email=email)
    group = reference(receipt)
    code = re.search(r'one-time code <strong>([0-9]{8})', receipt)[1]
    assert group not in request("/account?reference=" + group, browser=other)
    account(other, "cancel", 403, reference=group, item="GE-1003", reason="Test")
    assert "invalid" in account(other, "verify", reference=group, code="00000000")
    page = account(guest, "verify", reference=group, code=code)
    assert "Private venue" in page and "GE-1003" in page and "Guest A" not in page
    assert "invalid" in account(other, "verify", reference=group, code=code)
    assert code not in request("/booking", browser=guest)
    post("service-confirm", "Could not save", id=7, vendor=6, rate=12000)
    post("service-quote", id=7, rate=15000)
    post("service-confirm", "Could not save", id=7, vendor=6)
    assert "15,000" in request("/account", browser=guest)
    account(other, "accept", 403, reference=group, item="SR-0007")
    assert "Quote accepted" in account(guest, "accept", reference=group, item="SR-0007", rate=1)
    post("service-confirm", id=7, vendor=6)
    post("confirm", id=1003)
    assert "Cancellation requested" in account(guest, "cancel", reference=group, item="GE-1003", reason="Changed date")
    assert "Changed date" in request("/admin/bookings?filter=cancellation")
    assert "5 of 6 free" in request("/admin/rooms?date=" + str(day))
    post("paid", "Could not save", id=1003)
    post("cancel", id=1003)
    assert "6 of 6 free" in request("/admin/rooms?date=" + str(day))
    assert "Cancellation requested" in account(guest, "cancel", reference=group, item="SR-0007", reason="Example review")
    post("service-keep", id=7)
    post("service-paid", id=7)
    page = request("/account", browser=guest)
    assert "Staff declined" in page and "Paid" in page and "Cancelled" in page and "15,000" in page
    account(guest, "logout")
    assert group not in request("/account", browser=guest)
    assert group not in request("/booking", browser=guest)
    assert "No bookings yet" in account(customer, "register", username="sample", password=password)
    assert "No bookings yet" in account(other, "register", username="another", password=password)
    assert "Added to your booking" in basket(customer, "add", **meal)
    receipt = basket(customer, "submit", name="Member party")
    member_group = reference(receipt)
    assert "one-time code" not in receipt
    assert member_group in request("/account", browser=customer)
    assert member_group not in request("/account", browser=other)
    account(other, "cancel", 403, reference=member_group, item="SR-0008", reason="Other account")
    account(customer, "cancel", 403, reference=member_group, item="SR-0007", reason="Wrong group")
    vendor = browser()
    post("vendor-login", id=6, username="caterer", password=password)
    def vendor_action(action, **values):
        csrf = token(request("/vendor", browser=vendor))
        return request("/vendor/" + action, fields=dict(values, __RequestVerificationToken=csrf), browser=vendor)
    assert "Nila Caterers" in vendor_action("login", username="caterer", password=password)
    assert "Awaiting customer decision" in vendor_action("accept", reference="SR-0008", rate=12000)
    assert "Check the form" in vendor_action("accept", reference="SR-0008", rate=1)
    assert "12,000" in request("/account", browser=customer)
    assert "Quote declined" in account(customer, "decline", reference=member_group, item="SR-0008")
    post("service-confirm", "Could not save", id=8, vendor=6)
    inbox = Path(root) / "artifacts/guest-inbox.txt"
    account(customer, "resend", reference=group, email="other@example.test")
    assert not inbox.exists()
    account(customer, "resend", reference=group, email=email)
    replacement = re.search(r'One-time code ([0-9]{8})', inbox.read_text())[1]
    request("/artifacts/guest-inbox.txt", 404)
    for _ in range(5):
        assert "invalid" in account(other, "verify", reference=group, code="00000000")
    assert "invalid" in account(customer, "verify", reference=group, code=replacement)
    account(customer, "resend", reference=group, email=email)
    replacement = re.search(r'One-time code ([0-9]{8})', inbox.read_text())[1]
    page = account(customer, "verify", reference=group, code=replacement)
    assert member_group in page and group in page
    assert "invalid" in account(other, "verify", reference=group, code=replacement)
    account(customer, "logout")
    assert "Check your credentials" in account(customer, "login", username="sample", password="wrong")
    assert member_group in account(customer, "login", username="sample", password=password)
    persisted = (Path(root) / "artifacts/local-demo.json").read_text()
    assert password not in persisted and replacement not in persisted
    return customer, group
