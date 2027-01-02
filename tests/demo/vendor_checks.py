"""Exercise local vendor registration, moderation and business isolation."""
import datetime
import http.cookiejar
from pathlib import Path
import re
import secrets
import urllib.request


def verify_vendors(request, post, root):
    def browser():
        return urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))

    kitchen, lodge, customer = browser(), browser(), browser()
    secret = secrets.token_urlsafe(20)
    day = datetime.date.today() + datetime.timedelta(days=8)
    tomorrow = day + datetime.timedelta(days=1)

    def token(page):
        return re.search('name="__RequestVerificationToken"[^>]*value="([^"]+)"', page)[1]

    def vendor(user, operation, status=200, **values):
        csrf = token(request("/vendor", browser=user))
        return request("/vendor/" + operation, status, dict(values, __RequestVerificationToken=csrf), browser=user)

    def upload(user, image, values):
        boundary = secrets.token_hex(16)
        fields = dict(values, __RequestVerificationToken=token(request("/vendor", browser=user)))
        content = b"".join((f'--{boundary}\r\nContent-Disposition: form-data; name="{key}"\r\n\r\n{value}\r\n').encode()
                           for key, value in fields.items())
        content += (f'--{boundary}\r\nContent-Disposition: form-data; name="cover"; filename="cover.jpg"\r\n'
                    'Content-Type: image/jpeg\r\n\r\n').encode() + image + f'\r\n--{boundary}--\r\n'.encode()
        return request("/vendor/listing", fields=content, browser=user,
                       headers={"Content-Type": "multipart/form-data; boundary=" + boundary})

    def revision(name):
        page = request("/admin/vendors?search=" + name)
        return re.search('name="version" value="([^"]+)"', page)[1]

    def basket(action, **values):
        page = request("/booking", browser=customer)
        if 'name="revision"' not in page:
            page = request("/services/catering", browser=customer)
        key = re.search('name="revision" value="([^"]+)"', page)[1]
        return request("/booking/" + action, fields=dict(values, __RequestVerificationToken=token(page),
                                                         revision=key), browser=customer)

    request("/vendor/register", 400, fields={}, browser=kitchen)
    form = dict(name="Portal Kitchen", username="kitchen", email="cook@example.test", password=secret)
    assert "Check the form" in vendor(kitchen, "register", service="Flowers", **form)
    assert "Pending" in vendor(kitchen, "register", service="Catering", **form)
    assert "Pending" in vendor(lodge, "register", service="Accommodation", name="Portal Lodge",
                               username="lodge", email="lodge@example.test", password=secret)
    assert "Staff access" in request("/admin", browser=kitchen)
    vendor(kitchen, "close", 403, day=day)
    vendor(kitchen, "approve", 403, id=7)
    menu = {"price-sadya": 255, "price-breakfast": 100, "price-buffet": 400, "description": "Courtyard meals"}
    assert "Choose a JPEG" in upload(kitchen, b"invalid", menu)
    image = Path("src/GuruvayurEvents.Web/wwwroot/demo/catering-1.jpg").read_bytes()
    assert "Submitted for review" in upload(kitchen, image, menu)
    assert "data:image/jpeg;base64," in request("/admin/vendors?search=Kitchen")
    assert "data:image/jpeg;base64," not in request("/services/catering")
    first = revision("Kitchen")
    post("listing-approve", "Could not save", id=7, version=first)
    post("approve", id=7)
    assert "Portal Kitchen" not in request("/services/catering")
    post("listing-return", id=7, version=first, reason="Please confirm the menu")
    assert "Please confirm the menu" in request("/vendor", browser=kitchen)
    vendor(kitchen, "listing", **menu)
    post("listing-approve", "Could not save", id=7, version=first)
    post("listing-approve", id=7, version=revision("Kitchen"))
    public = request("/services/catering?guests=100")
    assert "data:image/jpeg;base64," in public
    assert "Courtyard meals" in public and "25,500" in public and "cook@example.test" not in public
    assert "Portal Kitchen" not in request("/vendor", browser=lodge)
    vendor(lodge, "profile", id=7, name="Other", email="updated@example.test")
    assert "updated@example.test" not in request("/vendor", browser=kitchen)
    vendor(lodge, "listing", description="Lakeside rooms", quantity=2, type="Deluxe", **{"price-night": 1900})
    post("approve", id=8)
    assert "Portal Lodge" not in request("/services/stays")
    post("listing-approve", id=8, version=revision("Lodge"))
    assert "Lakeside rooms" in request("/services/stays")
    vendor(lodge, "close", day=tomorrow)
    assert "Portal Lodge" not in request(f"/services/stays?arrival={day}&departure={tomorrow + datetime.timedelta(days=1)}")
    vendor(lodge, "open", day=tomorrow)
    post("request", id=3, arrival=day, departure=tomorrow, name="Room customer")
    vendor(kitchen, "accept", 403, reference="GE-1003", vendor=8)
    vendor(lodge, "decline", 403, reference="GE-1002")
    assert "Confirmed" in vendor(lodge, "accept", reference="GE-1003")
    assert "confirmed booking uses" in vendor(lodge, "close", day=day)
    meal = dict(service="catering", day=day, vendor=7, menu="sadya", guests=100,
                meal="Lunch", venue="Private garden", diet="Vegetarian")
    assert "25,500" in basket("add", **meal)
    vendor(kitchen, "close", day=day)
    assert "Catering capacity unavailable" in basket("submit", name="Catering guest", email="lunch@example.test")
    vendor(kitchen, "open", day=day)
    vendor(kitchen, "listing", **(menu | {"price-sadya": 260}))
    assert "25,500" in request("/services/catering?guests=100")
    post("listing-approve", id=7, version=revision("Kitchen"))
    assert "rate changed" in basket("submit", name="Catering guest", email="lunch@example.test")
    basket("remove", index=0)
    assert "26,000" in basket("add", **meal)
    assert "Request received" in basket("submit", name="Catering guest", email="lunch@example.test")
    assert "Private garden" not in request("/vendor", browser=lodge)
    vendor(lodge, "accept", 403, reference="SR-0007")
    vendor(kitchen, "close", day=day)
    assert "Availability changed" in vendor(kitchen, "accept", reference="SR-0007")
    vendor(kitchen, "open", day=day)
    assert "Confirmed" in vendor(kitchen, "accept", reference="SR-0007", rate=1)
    post("service-paid", id=7)
    assert "26,000" in request("/vendor", browser=kitchen)
    post("catering-request", **(meal | dict(name="Custom order", menu="custom", details="Dessert bar", day=tomorrow)))
    assert "Quote requested" in vendor(kitchen, "accept", reference="SR-0008")
    assert "42,000" in vendor(kitchen, "accept", reference="SR-0008", rate=42000)
    post("catering-request", **(meal | dict(name="Dinner", menu="buffet", meal="Dinner")))
    assert "Cancelled" in vendor(kitchen, "decline", reference="SR-0009")
    post("pause", id=7, reason="Review")
    assert "Vendor access" in request("/vendor", browser=kitchen)
    assert "Login unavailable" in vendor(kitchen, "login", username="kitchen", password=secret)
    post("resume", id=7)
    assert "Portal Kitchen" in vendor(kitchen, "login", username="kitchen", password=secret)
    assert "Vendor access" in vendor(kitchen, "logout")
    post("vendor-login", id=3, username="hall", password=secret)
    assert "Sandalwood Hall" in vendor(kitchen, "login", username="hall", password=secret)
    assert secret not in (Path(root) / "artifacts/local-demo.json").read_text()
    assert "Vendor accepted" in request("/admin/vendors?search=Kitchen")
    for vid, key, name, rates, fields, amount, blocked in [
        (3, "halls", "Sandalwood", dict(morning=21750, evening=26000, full=45000),
         dict(slot="Morning", guests=50), "21,750", "No slots left"),
        (4, "photography", "Jasmine", dict(portraits=8800, film=21000, combined=39990, wedding=19000),
         dict(package="portraits", hours=3, time="08:00", venue="Event hall"), "10,800", "No coverage available"),
        (5, "makeup", "Malar", dict(classic=5850, hd=8900, reception=4100),
         dict(package="classic", extra="drape", time="08:00", venue="Event hall"), "6,450", "No appointments available")
    ]:
        partner = browser()
        post("vendor-login", id=vid, username=key, password=secret)
        assert name in vendor(partner, "login", username=key, password=secret)
        vendor(partner, "listing", description="Approved service " + key,
               **{"price-" + k: v for k, v in rates.items()})
        post("listing-approve", id=vid, version=revision(name))
        url = f"/services/{key}?arrival={day}&hours=3&extra=drape"
        page = request(url)
        assert "Approved service " + key in page and amount in page
        vendor(partner, "close", day=day)
        assert blocked in request(url)
        vendor(partner, "open", day=day)
        assert amount in basket("add", service=key, vendor=vid, day=day, rate=1, **fields)
