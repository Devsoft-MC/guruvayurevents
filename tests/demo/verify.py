"""Run from repository root after a Release build. Uses a private demo data directory."""
import datetime
import http.cookiejar
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from contextlib import contextmanager

from demo_server import base, client, dll, request, server, sign_in

def customer_post(service, **fields):
    path = {"stays": "stays/1", "flowers": "flowers?product=rose"}.get(service, service)
    page = request("/services/" + path)
    token = re.search('name="__RequestVerificationToken"[^>]*value="([^"]+)"', page)[1]
    return request("/services/" + service + "/request", fields=dict(fields, __RequestVerificationToken=token))

def post(action, message="Saved locally.", **fields):
    page = request("/admin/bookings")
    token = re.search('name="__RequestVerificationToken"[^>]*value="([^"]+)"', page)[1]
    body = request("/admin/action/" + action, fields=dict(fields, __RequestVerificationToken=token))
    assert message in body, (action, body[:400])
    return body

with tempfile.TemporaryDirectory() as tmp:
    (Path(tmp) / "appsettings.json").write_bytes((dll.parent / "appsettings.json").read_bytes())
    for mode, enabled in [("Production", "true"), ("Development", "false")]:
        with server(tmp, mode, enabled):
            request("/admin", 404)
            request("/vendor", 404)
            request("/account", 404)
            request("/admin/action/approve", 404, {"id": 3})
            assert "Demo Admin" not in request("/")
    with server(tmp, "Development", "true"):
        assert len(set(re.findall('href="/services/([a-z]+)"', request("/")))) == 7
        for path in ("", "/payments", "/bookings", "/vendors", "/rooms", "/stays"):
            access = request("/admin" + path)
            assert "Staff access" in access and "Demo Admin" not in access and "Guest A" not in access
            assert "GE-1001" not in access and 'name="key" value="' not in access
        request("/admin/action/paid", 404, {"id": 1001})
        request("/admin/action/profile", 404, {"id": 1, "name": "blocked"})
        request("/admin/action/pause", 404, {"id": 1, "reason": "blocked"})
        assert "shortcut has expired" in request("/demo-staff", fields={"key": "invalid"})
        request("/artifacts/staff.html", 404)
        for service in ("stays", "tours", "flowers", "makeup", "halls", "photography", "catering"):
            page = request("/services/" + service)
            for private in ("/admin", "Demo Admin", "Booking requests", "Test guest", "Guest A",
                            "Payments", "Record full payment", "Example quote", 'name="rate"'):
                assert private not in page, (service, private)
        sign_in(tmp)
        assert "Demo Admin" in request("/admin")
        request("/admin", 403, headers={"X-Forwarded-For": "192.0.2.2"})
        request("/admin", 403, headers={"Host": "example.org"})
        request("/admin/action/approve", 400, {"id": 3})
        directory = request("/admin/vendors")
        assert "Ambadi Flowermart" in directory and "Vinayaka Tours" in directory
        for service in ("Flowers", "Transportation"):
            assert f"<option>{service}</option>" not in directory
            post("vendor", "Could not save", name="Other", service=service)
        post("vendor", "Could not save", name="vinayaka tours", service="Accommodation")
        post("vendor", name="Test vendor", service="Accommodation")
        post("profile", "Could not save", id=7, name="Test vendor", phone="bad")
        post("profile", "Could not save", id=7, name="Ambadi Flowermart")
        post("profile", "already exists", id=7, name="Lotus Court")
        post("profile", id=7, name="Test vendor", contact="Private operator", email="staff@example.test", phone="+91 00000 00000")
        matches = request("/admin/vendors?category=Accommodation&status=Pending&search=private")
        assert "Test vendor" in matches and "Lotus Court" not in matches and "staff@example.test" in matches
        post("approve", id=7)
        post("room", id=7, name="Test property", type="Suite", quantity=1, rate=2000)
        post("rate", id=3, rate=2300)
        day = datetime.date.today() + datetime.timedelta(days=3)
        overview = request("/admin")
        sidebar, workspace = overview.split("</aside>", 1)
        assert "Administration</span>" in sidebar and 'href="/admin/vendors"' in sidebar
        assert "/admin/vendors" not in workspace and workspace.count('class="service-card"') == 7
        assert "awaiting approval" in directory
        assert "Rooms free today" not in overview and "Ambadi Flowermart" in overview and "Vinayaka Tours" in overview
        assert "Request a stay" in request("/admin/stays")
        for index, key in enumerate(["flowers", "tours", "halls", "makeup", "photography", "catering"], 7):
            assert f'/admin/{key}' in overview
            catalogue = request("/admin/" + key)
            assert "catalogue-search" in catalogue
            if key == "halls":
                post("hall-request", vendor=3, name="Sample halls", day=day, guests=100, slot="Evening")
            elif key == "makeup":
                post("makeup-request", vendor=5, name="Sample makeup", day=day, package="classic", time="06:00", venue="Test venue")
            elif key == "photography":
                post("photo-request", vendor=4, name="Sample photography", day=day, package="film",
                     hours=4, time="07:00", venue="Demo venue")
            elif key == "catering":
                post("catering-request", vendor=6, name="Sample catering", day=day, menu="breakfast",
                     meal="Breakfast", guests=100, diet="Vegetarian", venue="Breakfast hall")
            else:
                post("service-request", service=key, name="Sample " + key, day=day, rate=800, details="Test event")
            assert "Sample " + key in request("/admin/bookings?category=" + key)
        post("service-confirm", id=7)
        post("service-paid", id=7)
        post("service-paid", "Could not save", id=7)
        post("service-cancel", id=8)
        post("service-confirm", "Could not save", id=8)
        post("pause", id=3, reason="Closed")
        post("service-confirm", "Could not save", id=9, vendor=3)
        post("resume", id=3)
        post("service-confirm", "Could not save", id=9, vendor=7)
        post("service-confirm", id=9, vendor=3)
        assert "/demo/halls-1.jpg" in request("/admin/halls")
        post("hall-request", vendor=3, name="Venue test", day=day, guests=300, slot="Morning")
        assert "Venue test" in request("/admin/halls")
        post("service-confirm", "Could not save", id=13, vendor=7)
        post("service-confirm", id=13, vendor=3)
        post("service-request", "Could not save", service="tours", vendor=3, name="Test", day=day, rate=800, details="Van")
        assert "<h2>Ambadi Flowermart</h2>" in request("/services/flowers")
        assert "<strong>Ambadi Flowermart</strong>" in request("/admin/flowers")
        assert "/demo/flowers-1.jpg" in request("/admin/flowers?search=jasmine")
        assert "/demo/flowers-2.jpg" not in request("/admin/flowers?search=jasmine")
        flowers = request("/admin/payments?category=flowers")
        assert "Sample flowers" in flowers and "Sample halls" not in flowers
        assert "Sample halls" in request("/admin/payments?category=halls")
        assert "Sample flowers" not in request("/admin/bookings?filter=Pending")
        for name in ["Test A", "Test B"]:
            post("request", name=name, id=3, arrival=day, departure=day + datetime.timedelta(days=2))
        post("pause", "Could not save", id=7, reason=" ")
        post("pause", id=7, reason="Temporary maintenance")
        assert "Test property" not in request("/services/stays")
        post("confirm", "Could not save", id=1003)
        post("approve", "Could not save", id=7)
        assert "Temporary maintenance" in request("/admin/vendors?status=Paused")
        post("resume", id=7)
        public = request("/services/stays")
        assert "Test property" in public and "Private operator" not in public and "staff@example.test" not in public
        post("confirm", id=1003)
        post("confirm", "No room available", id=1004)
        assert "0 of 1 free" in request("/admin/rooms?date=" + day.isoformat())
        start = day - datetime.timedelta(days=1)
        search = f"/admin/stays?search=Test&arrival={start}&departure="
        assert "Test property" in request(search + str(day)).split('id="requests"')[0]
        assert "No matching listings" in request(search + str(day + datetime.timedelta(days=1)))
        post("request", "sold out", name="Test C", id=3, arrival=start, departure=day + datetime.timedelta(days=1))
        post("cancel", id=1003)
        post("confirm", id=1004)
        post("paid", id=1004)
        post("paid", "Could not save", id=1004)
        tomorrow = day + datetime.timedelta(days=1)
        assert "Request received" in customer_post("stays", id=1, name="Customer stay", arrival=day, departure=tomorrow)
        fields = dict(listing="Rose garlands", name="Customer flowers", day=day, details="3 pairs")
        assert "Request received" not in customer_post("flowers", rate=1, **fields)
        assert "Request received" in customer_post("flowers", **fields)
        assert "Customer flowers" not in request("/services/flowers")
        assert "Customer stay" in request("/admin/bookings")
        assert "Customer flowers" in request("/admin/flowers")
        post("service-confirm", "Could not save", id=14)
        post("service-confirm", id=14, rate=700)
        assert "Customer flowers" in request("/admin/payments")
        post("pause", id=3, reason="Venue renovations")
        assert "Sandalwood Hall" not in request("/services/halls")
        assert "Venue test" in request("/admin/payments")
        post("pause", id=7, reason="Seasonal closure")
        assert "Test B" in request("/admin/payments")
        # Grouped guest checkout, with a separate anonymous basket for each browser.
        def basket(action, **fields):
            if action in ("add", "now"):
                page = request("/services/tours?package=cochin" if fields.get("service") == "tours"
                               else "/services/flowers?product=rose")
            else:
                page = request("/booking")
            revision = re.search('name="revision" value="([^"]+)"', page)[1]
            token = re.search('name="__RequestVerificationToken"[^>]*value="([^"]+)"', page)[1]
            return request("/booking/" + action, fields=dict(fields, revision=revision, __RequestVerificationToken=token))

        assert "View property" in request("/services/stays")
        assert "Pay at property" in request("/services/stays/1")
        assert "Property unavailable" in request("/services/stays/3")
        assert "No rooms fit" in request("/services/stays/1?adults=5")
        assert "Choose a stay" in request(f"/services/stays/1?arrival={day}&departure={day}")
        stay = dict(service="stays", day=day, departure=tomorrow, adults=2, children=0, id=1)
        assert "fits your group" in basket("add", **dict(stay, adults=5))
        assert "Accommodation subtotal" in basket("add", **stay)
        assert "already in the basket" in basket("add", **stay)
        shop = request("/services/flowers")
        assert "Ambadi Flowermart" in shop and shop.count("?category=") == 8
        slugs = set()
        for category in re.findall(r'/services/flowers[?]category=([a-z]+)', shop):
            page = request("/services/flowers?category=" + category)
            products = re.findall(r'/services/flowers[?]product=([a-z-]+)', page)
            assert len(products) == 7
            slugs.update(products)
        assert len(slugs) == 56
        assert "Request Quotation" in request("/services/flowers?product=wedding-stage")
        assert "Book Now" in request("/services/flowers?product=gift-basket")
        bouquets = request("/services/flowers?category=Bouquets")
        assert "Pink rose bouquet" in bouquets and "Jasmine garlands" not in bouquets
        assert "Loose jasmine buds" in request("/services/flowers?search=buds")
        flower = dict(service="flowers", day=day, product="rose", option="Deep pink", quantity=2,
                      method="Delivery", time="08:30", destination="Demo wedding hall", details="Two pairs")
        for bad in (dict(quantity=0), dict(quantity=101), dict(option="invalid"), dict(destination=" "),
                    dict(method="invalid"), dict(time="25:00"), dict(product="invalid")):
            assert "Added to your booking" not in basket("add", **(flower | bad))
        added = basket("add", **flower)
        assert "Added to your booking" in added and "Demo wedding hall" in added and "08:30 IST" in added
        assert "already in the basket" in basket("add", **flower)
        assert "basket is empty" in urllib.request.urlopen(base+"/booking").read().decode()
        post("rate", id=1, rate=2600)
        assert "rate changed" in basket("submit", name="Group test")
        assert "Group test" not in request("/admin/bookings")
        assert "Item removed" in basket("remove", index=0)
        assert "Added to your booking" in basket("now", **stay)
        tours = request("/services/tours")
        assert "Vinayaka Tours" in tours and "Sightseeing Packages" in tours and "Kerala Sightseeing" not in tours
        groups = re.findall(r'/services/tours[?]category=([a-z]+)', tours)
        assert len(groups) == 8
        for category in groups:
            assert request("/services/tours?category="+category).count("?package=") == 2
        assert "Mysuru heritage" in request("/services/tours?search=mysuru")
        ride = dict(service="tours", day=day, package="taxi", details="Station collection", pickup="Demo Park",
                    drop="Demo Hotel", passengers=3, bags=2, time="09:30")
        for bad in [dict(passengers=5),dict(bags=3),dict(bags=-1),dict(drop=""),dict(time="24:00"),dict(package="invalid")]:
            assert "Added to your booking" not in basket("add", **(ride | bad))
        page = basket("add", **ride)
        assert "Awaiting a quote for 2" in page
        post("resume", id=3)
        post("vendor", name="Practice salon", service="Bridal makeup")
        post("approve", id=8)
        hall = dict(service="halls", vendor=3, day=tomorrow, guests=120, slot="Morning", rate=1)
        assert "Sandalwood Hall" not in request("/services/halls?guests=301")
        assert "Sandalwood Hall" in request(f"/services/halls?arrival={day}&guests=&search=parking")
        assert "Sandalwood Hall" not in request("/services/halls?search=lift")
        assert "No slots left" in request(f"/services/halls?arrival={day}")
        assert "Hall slot unavailable" in basket("add", **(hall | dict(day=day)))
        for bad in [dict(guests=301), dict(guests=0), dict(slot="Night"), dict(vendor=1)]:
            assert "Added to your booking" not in basket("add", **(hall | bad))
        assert "25,000" in basket("add", **hall)
        assert "Hall slot unavailable" in basket("add", **(hall | dict(slot="Full day")))
        makeup = dict(service="makeup", vendor=8, package="custom", time="06:00", day=day,
                      venue="Sample mandapam", details="Traditional look")
        assert "Practice salon" not in request("/services/makeup?search=Malar")
        looks = request("/services/makeup?package=hd&extra=drape&extra=flowers")
        assert "Malar Bridal Studio" in looks and "8,900" in looks and "240 min" in looks
        assert 'value="17:00"' in looks and 'value="18:00"' not in looks
        for bad in [dict(vendor=3), dict(time="06:15"), dict(time="19:00"), dict(package="other"),
                    dict(details=""), dict(venue=""), dict(extra="other")]:
            assert "Added to your booking" not in basket("add", **(makeup | bad))
        assert "Added to your booking" in basket("add", **makeup)
        assert "Artist unavailable" in basket("add", **(makeup | dict(time="08:00")))
        photo = dict(service="photography", vendor=4, package="custom", hours=6, day=day,
                     time="06:00", venue="Sample courtyard", details="Family film and portraits")
        portfolio = request("/services/photography?package=combined&hours=8")
        assert "Jasmine Studio" in portfolio and "46,000" in portfolio and "30-page album" in portfolio
        assert 'value="15:00"' in portfolio and 'value="16:00"' not in portfolio
        assert "Jasmine Studio" not in request("/services/photography?search=unmatched")
        for bad in [dict(vendor=5), dict(package="bad"), dict(time="06:15"), dict(time="18:00"),
                    dict(hours=13), dict(hours=0), dict(venue=""), dict(details=""), dict(package="film", hours=3)]:
            assert "Added to your booking" not in basket("add", **(photo | bad))
        post("service-request", "Could not save", service="photography", name="Legacy", day=day, details="Test", rate=800)
        assert "Added to your booking" in basket("add", **photo)
        assert "Studio unavailable" in basket("add", **(photo | dict(time="11:00")))
        meal = dict(service="catering", day=day, vendor=6, menu="custom", guests=180, meal="Lunch",
                    venue="Practice pavilion", diet="Vegan", details="Vegetable curries and rice")
        menus = request(f"/services/catering?menu=sadya&arrival={day}&guests=100")
        assert "Nila Caterers" in menus and "32,000" in menus and "Wedding sadya" in menus
        assert 'value="Lunch"' in menus and 'value="Dinner"' not in menus
        assert "Nila Caterers" not in request("/services/catering?guests=301")
        for bad in [dict(vendor=4), dict(menu="unknown"), dict(meal="Midnight"), dict(menu="breakfast"),
                    dict(guests=0), dict(guests=301), dict(diet="unknown"), dict(venue=""), dict(details=""),
                    dict(menu="sadya", diet="Other", details="")]:
            assert "Added to your booking" not in basket("add", **(meal | bad))
        post("service-request", "Could not save", service="catering", name="Old form", day=day, rate=1, details="Lunch")
        page = basket("add", **meal)
        assert "Catering capacity unavailable" in basket("add", **(meal | dict(guests=121)))
        assert "Added to your booking" in page
        assert "Awaiting a quote for 5" in page
        post("pause", id=3, reason="Testing unavailable listing")
        assert "provider or listing is unavailable" in basket("submit", name="Group test")
        assert "Group test" not in request("/admin/bookings")
        post("resume", id=3)
        page = request("/booking")
        token = re.search('name="__RequestVerificationToken"[^>]*value="([^"]+)"', page)[1]
        revision = re.search('name="revision" value="([^"]+)"', page)[1]
        checkout = dict(name="Group test", email="group@example.test", revision=revision, __RequestVerificationToken=token)
        receipt = request("/booking/submit", fields=checkout)
        group = re.search(r'Booking reference (GE-[A-F0-9]{12})', receipt)[1]
        request("/booking/submit", fields=checkout)
        assert group not in urllib.request.urlopen(base+"/booking").read().decode()
        grouped = request("/admin/bookings?reference=" + group)
        assert grouped.count("Group test") == 7 and grouped.count('class="line booking"') == 7
        assert "Two pairs" in grouped and "Station collection" in grouped and "Pay at property" in grouped
        assert request("/admin/bookings").count("Group test") == 7
        schedule = request(f"/admin/flowers?method=Delivery&date={day}")
        assert "Demo wedding hall" in schedule and "Two pairs" in schedule
        assert "Two pairs" not in request("/admin/flowers?method=Pickup")
        assert "Demo wedding hall" not in request("/services/flowers?product=rose")
        post("flower-stage", "Could not save", id=15, stage="Preparing")
        def authorize_guest(proof):
            guest = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
            def send(action, **fields):
                page = request("/account", browser=guest)
                csrf = re.search('name="__RequestVerificationToken"[^>]*value="([^"]+)"', page)[1]
                return request("/account/" + action, fields=dict(fields, __RequestVerificationToken=csrf), browser=guest)
            ref = re.search(r'Booking reference (GE-[A-F0-9]{12})', proof)[1]
            code = re.search(r'one-time code <strong>([0-9]{8})', proof)[1]
            assert ref in send("verify", reference=ref, code=code)
            def accept(item, amount):
                post("service-quote", id=item, rate=amount)
                assert "Quote accepted" in send("accept", reference=ref, item=f"SR-{item:04}")
            return accept
        accept_quote = authorize_guest(receipt)
        accept_quote(15, 1200)
        post("service-confirm", id=15)
        post("service-paid", id=15)
        post("flower-stage", "Could not save", id=15, stage="Delivered")
        post("flower-stage", id=15, stage="Preparing")
        post("flower-stage", "Could not save", id=15, stage="Preparing")
        post("flower-stage", id=15, stage="Out for delivery")
        post("flower-stage", id=15, stage="Delivered")
        pickup = dict(product="lilies", option="Petite", quantity=1, method="Pickup",
                      day=tomorrow, time="10:30", details="Demo pickup", name="Pickup guest")
        post("flower-request", **pickup)
        assert "Pickup guest" in request("/admin/flowers?method=Pickup")
        post("service-confirm", id=21, rate=500)
        post("flower-stage", id=21, stage="Preparing")
        post("flower-stage", id=21, stage="Ready for pickup")
        post("flower-stage", id=21, stage="Collected")
        post("service-cancel", "Could not save", id=21)
        setup = dict(service="flowers", product="wedding-stage", option="Traditional Kerala", quantity=1,
                     day=tomorrow, time="08:00", method="Setup", destination="Demo venue", budget="45000")
        for bad in [dict(destination=""), dict(method="Pickup"), dict(budget="-1"), dict(budget="abc")]:
            assert "Added to your booking" not in basket("add", **(setup | bad))
        assert "Budget INR 45000" in basket("add", **setup)
        fixed = dict(service="flowers", product="gift-basket", option="Blush", quantity=2,
                     day=tomorrow, time="08:00", method="Pickup", rate=1)
        mixed = basket("now", **fixed)
        assert "2,900" in mixed and "Awaiting a quote for 1 service." in mixed
        flower_receipt = basket("submit", name="Flower test", email="flowers@example.test")
        assert "Request received" in flower_receipt
        authorize_guest(flower_receipt)(22, 42000)
        assert "Budget INR 45000" in request("/admin/flowers?method=Setup")
        assert "2,900" in request("/admin/flowers?method=Pickup")
        post("service-confirm", id=23)
        post("service-confirm", id=22, rate=42000)
        for stage in ["Preparing", "Setting up", "Completed"]:
            post("flower-stage", id=22, stage=stage)
        post("service-cancel", "Could not save", id=22)
        post("fleet-add", kind="Sedan", name="Test car")
        post("fleet-add", kind="Driver", name="Test driver")
        post("fleet-pause", name="Test car")
        post("service-confirm", "Could not save", id=16, car="Test car", driver="Test driver")
        accept_quote(16, 750)
        post("service-confirm", "Vehicle or driver unavailable", id=16, car="Test car", driver="Test driver", rate=750)
        post("fleet-resume", name="Test car")
        post("service-confirm", id=16, car="Test car", driver="Test driver", rate=750)
        post("fleet-pause", "Vehicle or driver unavailable", name="Test driver")
        fixed_ride = ride | dict(package="cochin", time="09:00", rate=1)
        page = basket("now", **fixed_ride)
        assert "2,800" in page and "Quote needed" not in page
        assert "Request received" in basket("submit", name="Airport guest", email="airport@example.test")
        post("service-confirm", "Vehicle or driver unavailable", id=24, car="Test car", driver="Driver A")
        post("service-confirm", "Vehicle or driver unavailable", id=24, car="Sedan 01", driver="Test driver")
        post("service-confirm", id=24, car="Sedan 01", driver="Driver A")
        post("service-paid", id=24)
        post("trip-stage", "Could not save", id=24, stage="Completed")
        post("trip-stage", id=24, stage="In progress")
        post("trip-stage", id=24, stage="Completed")
        post("trip-request", **(ride | dict(name="Later guest", time="10:30")))
        post("service-confirm", id=25, car="Test car", driver="Test driver", rate=700)
        assert "Test driver" not in request("/services/tours?package=taxi")
        assert "120 guests" in grouped
        assert "Added to your booking" in basket("add", **hall)
        post("hall-request", **(hall | dict(name="Competing event", slot="Full day")))
        post("service-confirm", id=17, vendor=3)
        post("service-confirm", "Hall slot unavailable", id=26, vendor=3)
        assert "Hall slot unavailable" in basket("submit", name="Stale event")
        calendar = request(f"/services/halls?arrival={tomorrow}")
        assert 'value="Morning"' not in calendar and 'value="Evening"' in calendar
        post("service-cancel", id=17)
        post("service-confirm", id=26, vendor=3)
        assert "No slots left" in request(f"/services/halls?arrival={tomorrow}")
        basket("remove", index=0)
        fixed_look = makeup | dict(package="classic", extra="drape", rate=1, time="08:00")
        assert "5,100" in basket("add", **fixed_look)
        post("makeup-request", **(fixed_look | dict(name="Competing artist request")))
        post("service-confirm", "Could not save", id=18, vendor=8)
        post("service-confirm", "Could not save", id=18, vendor=5, rate=8100)
        accept_quote(18, 8100)
        post("service-confirm", id=18, vendor=8, rate=8100)
        post("service-confirm", "Artist unavailable", id=27, vendor=8)
        assert "Artist unavailable" in basket("submit", name="Stale appointment")
        public = request(f"/services/makeup?arrival={day}&search=Practice")
        assert "Sample mandapam" not in public and 'value="08:00"' not in public and 'value="09:00"' in public
        post("service-cancel", id=18)
        post("service-confirm", id=27, vendor=8)
        assert "Competing artist request" in request(f"/admin/makeup?artist=8&date={day}")
        assert "Competing artist request" not in request("/admin/makeup?artist=5")
        assert "Competing artist request" not in request(f"/admin/makeup?date={tomorrow}")
        post("service-paid", id=27)
        basket("remove", index=0)
        fixed_photo = photo | dict(package="wedding", hours=5, time="10:00", rate=1)
        assert "21,000" in basket("add", **fixed_photo)
        post("pause", id=4, reason="Temporary closure")
        assert "Jasmine Studio" not in request("/services/photography")
        assert "provider or listing is unavailable" in basket("submit", name="Paused shoot")
        post("service-confirm", "Could not save", id=19, vendor=4, rate=12000)
        post("resume", id=4)
        post("photo-request", **(fixed_photo | dict(name="Competing shoot")))
        post("service-confirm", "Could not save", id=19, vendor=4)
        post("service-confirm", "Could not save", id=19, vendor=5, rate=12000)
        accept_quote(19, 12000)
        post("service-confirm", id=19, vendor=4, rate=12000)
        post("service-confirm", "Studio unavailable", id=28, vendor=4)
        assert "Studio unavailable" in basket("submit", name="Stale shoot")
        public = request(f"/services/photography?arrival={day}")
        assert "Sample courtyard" not in public and "Family film" not in public
        assert 'value="11:00"' not in public and 'value="12:00"' in public
        post("service-cancel", id=19)
        post("service-confirm", id=28, vendor=4)
        assert "Competing shoot" in request(f"/admin/photography?studio=4&date={day}")
        assert "Competing shoot" not in request(f"/admin/photography?date={tomorrow}")
        assert "Competing shoot" not in request("/admin/photography?studio=5")
        post("photo-stage", "Could not save", id=28, stage="Delivered")
        post("photo-stage", id=28, stage="Editing")
        post("service-cancel", "Could not save", id=28)
        post("service-paid", id=28)
        post("photo-stage", id=28, stage="Ready for delivery")
        post("photo-stage", id=28, stage="Delivered")
        post("photo-stage", "Could not save", id=28, stage="Editing")
        basket("remove", index=0)
        lunch = meal | dict(menu="sadya", guests=140, rate=1, diet="Vegetarian", details="Separate tables")
        assert "44,800" in basket("add", **lunch)
        post("pause", id=6, reason="Seasonal maintenance")
        assert "Nila Caterers" not in request("/services/catering")
        assert "provider or listing is unavailable" in basket("submit", name="Paused order")
        post("service-confirm", "Could not save", id=20, vendor=6, rate=50000)
        post("resume", id=6)
        post("catering-request", **(lunch | dict(name="Competing lunch")))
        post("service-confirm", "Could not save", id=20, vendor=6)
        post("service-confirm", "Could not save", id=20, vendor=5, rate=50000)
        accept_quote(20, 50000)
        post("service-confirm", id=20, vendor=6, rate=50000)
        post("service-confirm", "Catering capacity unavailable", id=29, vendor=6)
        assert "Catering capacity unavailable" in basket("submit", name="Stale order")
        public = request(f"/services/catering?menu=buffet&arrival={day}&guests=121")
        assert 'value="Lunch"' not in public and 'value="Dinner"' in public
        assert "Practice pavilion" not in public and "Vegetable curries" not in public
        assert "120 available" in request(f"/services/catering?menu=sadya&arrival={day}&guests=120")
        post("service-cancel", id=20)
        post("service-confirm", id=29, vendor=6)
        post("catering-request", **(lunch | dict(name="Second lunch", guests=160)))
        post("service-confirm", id=30, vendor=6)
        assert "No meal periods" in request(f"/services/catering?menu=sadya&arrival={day}&guests=1")
        schedule = request(f"/admin/catering?date={day}&caterer=6")
        assert "Second lunch" in schedule and "Separate tables" in schedule and "Vegetable curries" in schedule
        assert "Second lunch" not in request(f"/admin/catering?date={tomorrow}")
        assert "Second lunch" not in request("/admin/catering?caterer=5")
        post("catering-stage", "Could not save", id=29, stage="Completed")
        post("catering-stage", id=29, stage="Preparing")
        post("service-cancel", "Could not save", id=29)
        post("service-paid", id=29)
        post("catering-stage", id=29, stage="Serving")
        post("catering-stage", id=29, stage="Completed")
        post("catering-stage", "Could not save", id=29, stage="Preparing")
    with server(tmp, "Development", "true"):
        assert request("/admin/bookings?reference=" + group).count("Group test") == 7
        assert "Competing lunch" in request("/admin/payments?category=catering")
        assert "Completed" in request("/admin/catering")
        assert "No meal periods" in request(f"/services/catering?menu=sadya&arrival={day}&guests=1")
        assert "Competing shoot" in request("/admin/payments?category=photography")
        assert "Delivered" in request("/admin/photography")
        assert 'value="14:00"' not in request(f"/services/photography?arrival={day}")
        assert "Competing artist request" in request("/admin/payments?category=makeup")
        assert 'value="10:00"' not in request(f"/services/makeup?arrival={day}&search=Practice")
        assert "Completed" in request("/admin/tours")
        assert "Test driver" in request("/admin/tours")
        assert "Collected" in request("/admin/flowers?method=Pickup")
        assert "Delivered" in request("/admin/flowers?method=Delivery")
        paused = request("/admin/vendors?status=Paused")
        assert "Seasonal closure" in paused and "staff@example.test" in paused and "Resumed" in paused
        assert "Test property" not in request("/services/stays")
        assert "Sandalwood Hall" in request("/services/halls")
        assert "Sample flowers" in request("/admin/payments")
        assert "Test B" in request("/admin/payments")
        post("reset", reset="yes")
        assert "Test B" not in request("/admin/bookings")
        token = re.search('name="__RequestVerificationToken"[^>]*value="([^"]+)"', request("/admin"))[1]
        request("/admin/sign-out", fields=dict(__RequestVerificationToken=token))
        assert "Staff access" in request("/admin/payments")
    with server(tmp, "Development", "true"):
        sign_in(tmp)
        from staff_checks import verify_staff
        verify_staff(request, client, tmp)
    with server(tmp, "Development", "true"):
        assert "demo.user" in request("/admin/staff")
        from vendor_checks import verify_vendors
        verify_vendors(request, post, tmp)
    with server(tmp, "Development", "true"):
        assert "Courtyard meals" in request("/services/catering")
        assert "Portal Lodge" in request("/services/stays")
        from customer_checks import verify_customers
        customer, customer_group = verify_customers(request, post, tmp)
    with server(tmp, "Development", "true"):
        assert customer_group in request("/account", browser=customer)
print("Demo access, customer and guest history, staff permissions, persistence, vendor isolation, inventory, booking and payment checks passed.")
