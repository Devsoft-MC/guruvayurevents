"""Read-only customer journeys. Run against a private release or pass --public."""
from html.parser import HTMLParser
import http.client
import sys
from urllib.parse import parse_qs, urlsplit


class Page(HTMLParser):
    def __init__(self):
        super().__init__()
        self.language = self.canonical = None
        self.options = set()
        self.picked = set()
        self.links = set()
        self.images = set()
        self.chosen = set()
        self.services = set()

    def handle_starttag(self, tag, attrs):
        data = dict(attrs)
        if tag == "html":
            self.language = data["lang"]
        if tag == "link" and data.get("rel") == "canonical":
            self.canonical = data["href"]
        if tag == "input" and data.get("name") == "choice":
            self.options.add(data["value"])
            if "checked" in data:
                self.picked.add(data["value"])
        if tag == "a":
            self.links.add(data.get("href"))
        if tag == "img":
            self.images.add(data["src"])
        if tag == "input" and data.get("name") == "service":
            self.services.add(data["value"])
            if "checked" in data:
                self.chosen.add(data["value"])


def fetch(path, status=200):
    public = "--public" in sys.argv
    connection = (http.client.HTTPSConnection("www.guruvayurevents.com", timeout=15) if public
                  else http.client.HTTPConnection("127.0.0.1", 4120, timeout=10))
    try:
        connection.request("GET", path, headers={} if public else {"X-Forwarded-Proto": "https"})
        response = connection.getresponse()
        body = response.read()
        assert response.status == status, (path, response.status)
        if path.endswith(".jpg"):
            assert body.startswith(b"\xff\xd8"), path
            return
        page = Page()
        page.feed(body.decode())
        return page
    finally:
        connection.close()


keys = {"flowers", "stays", "tours", "halls", "makeup", "catering", "photography"}
for lang, suffix in [("en", ""), ("ml", "?lang=ml")]:
    for path in ["/", "/about", "/contact", *["/services/" + k for k in sorted(keys)]]:
        page = fetch(path + suffix)
        assert page.canonical == "https://www.guruvayurevents.com" + path + suffix, path
        assert page.language == lang
        if path.startswith("/services/"):
            assert len(page.options) == 3
    plan = fetch("/plan" + suffix)
    assert len(plan.options) == 21
    review = fetch("/enquire?choice=garlands&choice=sadya&choice=invalid&lang=" + lang)
    assert review.picked == {"garlands", "sadya"}
    assert review.chosen == {"flowers", "catering"} and review.language == lang
home = fetch("/")
assert {"/contact", "/about", "/enquire"} <= home.links
assert "/contact" in fetch("/about").links
assert "tel:+918157949456" in fetch("/contact").links
images = home.images.copy()
for key in sorted(keys):
    path = "/services/" + key
    assert path in home.links
    guide = fetch(path)
    images.update(guide.images)
    url = "/enquire?service=" + key
    assert url in guide.links
    form = fetch(url)
    assert form.services == keys and form.chosen == {key}
bundles = [url for url in home.links if url and url.count("service=") > 1]
assert len(bundles) == 2
for url in bundles:
    assert fetch(url).chosen == set(parse_qs(urlsplit(url).query)["service"])
assert not fetch("/enquire").chosen
fetch("/services/unknown", 404)
for path in sorted(images):
    fetch(path)
print(f"Verified bilingual metadata, 21 planner choices, 7 guides, {len(images)} images, 2 multi-service enquiries and contact links")
