"""Smoke test a private release over loopback. Public mode only checks routing and sign-in."""
import html
import http.client
import http.cookies
import re
import sys
import urllib.parse

public = "--public" in sys.argv
cookies = {}
password = sys.stdin.readline().strip()
assert password

def get(path, fields=None, status=200):
    connection = (http.client.HTTPSConnection("www.guruvayurevents.com", timeout=15) if public else
                  http.client.HTTPConnection("127.0.0.1", 4120, timeout=10))
    headers = {"Cookie": "; ".join(k+"="+v for k,v in cookies.items()
               if (k != "Guruvayur.EnquiryStaff" or path.startswith("/admin")))}
    if not public:
        headers["X-Forwarded-Proto"] = "https"
    if fields is not None:
        headers["Content-Type"] = "application/x-www-form-urlencoded"
    connection.request("GET" if fields is None else "POST", path,
                       None if fields is None else urllib.parse.urlencode(fields, doseq=True), headers)
    response = connection.getresponse()
    body = response.read()
    if path.endswith(".jpg"):
        assert response.status == 200 and body.startswith(b"\xff\xd8")
        connection.close()
        return
    body = body.decode()
    assert response.status == status, (path,response.status)
    for name,value in response.getheaders():
        if name.lower() == "set-cookie":
            for key,item in http.cookies.SimpleCookie(value).items():
                cookies[key] = item.value
    connection.close()
    return response.getheader("Location") if status == 302 else body

def post(path, page, **fields):
    fields["__RequestVerificationToken"] = re.search('name="__RequestVerificationToken"[^>]*value="([^"]+)"',page)[1]
    return get(path, fields, 302)

assert "Send an enquiry" in get("/")
assert ".enquiry-sheet" in get("/app.css")
get("/ambadi-logo.jpg")
get("/demo/flowers-1.jpg")
assert get("/admin/enquiries", status=302) == "/staff-access"
form = get("/enquire?service=flowers")
assert 'action="/enquire/submit"' in form and "fictional" not in form
assert form.count('name="service"') == 7
get("/enquire/submit",{},400)
get("/admin/enquiries/update",{},403)
if not public and "--bookings" in sys.argv:
    assert post("/staff-login", get("/staff-access"), username="viewer", password=password) == "/admin/enquiries"
    restricted = get("/admin/enquiries")
    assert "Today in India" not in restricted
    get("/admin/enquiries/book",{},403)
    assert post("/admin/sign-out",restricted) == "/"
assert post("/staff-login", get("/staff-access"), username="admin", password=password) == "/admin/enquiries"
page = get("/admin/enquiries")
assert "Filter by status" in page
if "--bookings" in sys.argv:
    assert "Add staff account" in get("/admin/staff")
    assert "Register external vendor" in get("/admin/vendors")
    assert "Add customer" in get("/admin/customers")
    get("/admin/bookings")
else:
    get("/admin/staff", status=404)
if not public:
    target = post("/enquire/submit",form,name="Release verification only",phone="0000000001",
                  service=["flowers","stays"],details="Synthetic deployment check",
                  choice=["garlands","room","sadya","invalid"],lang="ml")
    assert "lang=ml" in target
    reference = re.search(r"GE-[A-F0-9]{16}",get(target))[0]
    print(reference,flush=True)
    page = get("/admin/enquiries?stage=New")
    assert reference in page
    assert "Requested options: Wedding garlands, Hotel rooms" in page
    assert "Kerala sadya" not in page
    row = page.split(reference,1)[1]
    assert "updated=yes" in post("/admin/enquiries/update",page,
        id=re.search('name="id" value="([0-9]+)"',row)[1],
        revision=re.search('name="revision" value="([^"]+)"',row)[1],
        stage="Contacted", assigned="admin",note="Verification complete")
    page = get("/admin/enquiries?stage=Contacted")
    assert reference in page and "Verification complete" in page
    if "--bookings" in sys.argv:
        staff = "/admin/staff"
        assert "result=saved" in post(staff,get(staff),name="operator",password=password,level="booking",action="create")
        owner = cookies.copy()
        cookies.clear()
        assert post("/staff-login", get("/staff-access"), username="operator", password=password) == "/admin/enquiries"
        get(staff,status=404)
        get("/admin/vendors",status=404)
        get("/admin/customers")
        operator = cookies.copy()
        cookies.clear()
        cookies.update(owner)
        team = get(staff)
        stamp = re.search('name="revision" value="([^"]+)"',team)[1]
        assert "result=saved" in post(staff,team,name="operator",revision=stamp,action="disable")
        cookies.clear()
        cookies.update(operator)
        assert get("/admin/enquiries",status=302) == "/staff-access"
        cookies.clear()
        cookies.update(owner)
        vendors = "/admin/vendors"
        for service,expected in [("flowers","conflict"),("halls","saved")]:
            assert "result="+expected in post(vendors,get(vendors),name="Test venue",phone="12345678",service=service,action="create")
        for action in ["approve","pause","resume"]:
            vendor = get(vendors+"?search=venue")
            assert "Test venue" in vendor
            assert "result=saved" in post(vendors,vendor,action=action,
                id=re.search('name="id" value="([0-9]+)"',vendor)[1],
                revision=html.unescape(re.search('name="revision" value="([^"]+)"',vendor)[1]))
        # Isolated fixture with Flowers #1, Accommodation #2 and approved vendor #1.
        def fields(page):
            row = page.split(reference,1)[1]
            return dict(id=re.search('name="id" value="([0-9]+)"',row)[1],
                        revision=re.search('name="revision" value="([^"]+)"',row)[1])

        def update(page, stage):
            return post("/admin/enquiries/update", page, **fields(page), stage=stage, assigned="admin")

        assert "updated=yes" in update(page,"Confirmed")
        page = get("/admin/enquiries?stage=Confirmed")
        assert "Create booking" in page and "Paused stay" not in page
        data = {**fields(page),"customer":"0","checked":"yes","date-stays":"2027-12-03",
                "date-flowers":"2027-12-02","provider-flowers":"1-0","provider-stays":"2-1"}
        path = "/admin/enquiries/book"
        get(path,data,400)
        for invalid in [{"provider-stays":"2-2"},{"customer":"987654321"},{"checked":""},{"date-stays":""}]:
            assert "updated=conflict" in post(path,page,**(data | invalid))
        assert "updated=booked" in post(path,page,**data)
        assert "updated=conflict" in post(path,page,**data)
        page = get("/admin/enquiries?stage=Confirmed")
        assert "BK-"+reference in page and "Test stay" in page
        assert "updated=conflict" in update(page,"New")
        assert "updated=yes" in update(page,"Cancelled")
        page = get("/admin/enquiries?stage=Cancelled")
        assert "BK-"+reference in page and "updated=conflict" in update(page,"Confirmed")
        customer = re.search(r"Customer #([0-9]+)", page.split("BK-"+reference,1)[1])[1]
        target = post("/enquire/submit",form,name="Returning customer",phone="000 000 0001",
                      service=["flowers"],details="Synthetic return visit")
        reference = re.search(r"GE-[A-F0-9]{16}",get(target))[0]
        assert "updated=yes" in update(get("/admin/enquiries?stage=New"),"Confirmed")
        page = get("/admin/enquiries?stage=Confirmed")
        assert "Release verification only" in page
        assert "updated=booked" in post(path,page,**fields(page),customer=customer,checked="yes",
                                         **{"date-flowers":"2027-12-10","provider-flowers":"1-0"})
        page = get("/admin/enquiries?stage=Confirmed")
        assert "BK-"+reference in page and "Customer #"+customer in page
        assert re.search(r"[1-9][0-9]* booked",page)
        assert "updated=yes" in update(page,"Completed")
        customers = get("/admin/customers")
        assert "Booking history (2)" in customers
        assert "BK-"+reference in get("/admin/bookings?customer="+customer)
        assert "result=saved" in post("/admin/customers",customers,action="edit",id=customer,
            name="Updated customer",phone="12345678",revision="new")
        assert "Updated customer" in get("/admin/customers?search=Updated")
assert post("/admin/sign-out",page) == "/"
assert get("/admin/enquiries", status=302) == "/staff-access"
print("Release checks passed")
