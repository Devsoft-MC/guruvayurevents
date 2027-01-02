using System.Globalization;
using System.Text.Json;

namespace GuruvayurEvents.Web.Demo;

public record InHouseServices(string Flowers, string Transportation)
{
    public bool IsOperator(string name) => name.Equals(Flowers, StringComparison.OrdinalIgnoreCase)
        || name.Equals(Transportation, StringComparison.OrdinalIgnoreCase);
}

public record VendorChange(DateTimeOffset At, string Action, string Reason);
public record Vendor(int Id, string Name, string Service, bool Approved)
{
    [System.Text.Json.Serialization.JsonIgnore] public string Revision { get; init; } = "";
    [System.Text.Json.Serialization.JsonIgnore] public VendorAssignment[] Assignments { get; init; } = [];
    public string Contact { get; init; } = "";
    public string Phone { get; init; } = "";
    public string Email { get; init; } = "";
    public bool NeedsListing { get; init; }
    public VendorOffer? Draft { get; init; }
    public VendorOffer? Published { get; init; }
    public int? PortalRoom { get; init; }
    public string Feedback { get; init; } = "";
    public DateOnly[] ClosedDates { get; init; } = [];
    [System.Text.Json.Serialization.JsonIgnore]
    public bool Listed => Approved && (!NeedsListing || Published != null);
    public int Price(string key, int fallback) => Published?.Prices.GetValueOrDefault(key, fallback) ?? fallback;
    public bool Paused { get; init; }
    public VendorChange[] History { get; init; } = [];

    [System.Text.Json.Serialization.JsonIgnore]
    public string Status => Paused ? "Paused" : Approved ? "Approved" : "Pending";
}
public record Room(int Id, int VendorId, string Property, string Type, int Quantity, int Rate)
{
    // Sample occupancy until the property inventory provides individual limits.
    [System.Text.Json.Serialization.JsonIgnore]
    public int Capacity => Type switch { "Single" => 1, "Family suite" or "Apartment" => 5, "Deluxe" or "Studio" => 3, _ => 2 };
}
public record Stay(int Id, int RoomId, string Guest, DateOnly Arrival, DateOnly Departure,
    int Rate, string Status, bool Paid = false, string? Group = null, int Adults = 0, int Children = 0, Cancellation? Review = null)
{
    public long Total => (long)Rate * (Departure.DayNumber - Arrival.DayNumber);
    public string Reference => $"GE-{Id:0000}";
}

public partial record DemoData(Vendor[] Vendors, Room[] Rooms, Stay[] Stays)
{
    public ServiceRequest[] Requests { get; init; } = [];

    public IEnumerable<BookingRow> Bookings()
    {
        foreach (var stay in Stays)
        {
            var room = Rooms.Single(r => r.Id == stay.RoomId);
            yield return new(stay.Id, "stays", stay.Guest, stay.Arrival,
                $"{room.Property} · {room.Type} · Check-out {stay.Departure:dd MMM yyyy}",
                stay.Total, stay.Status, stay.Paid, room.VendorId, stay.Group, stay.Adults, stay.Children, Review: stay.Review);
        }
        foreach (var r in Requests)
            yield return new(r.Id, r.Service, r.Customer, r.Day, r.Details, r.Total, r.Status, r.Paid, r.VendorId, r.Group, Flowers: r.Flowers, Trip: r.Trip, Reservation: r.Reservation, Makeup: r.Makeup, Shoot: r.Shoot, Catering: r.Catering, Quote: r.Quote, Review: r.Review);
    }

    public static DateOnly Today => DateOnly.FromDateTime(DateTime.UtcNow.AddMinutes(330));

    public static DemoData Sample() => new(
        [new(1, "Lotus Court", "Accommodation", true), new(2, "Nila Residency", "Accommodation", true),
         new(3, "Sandalwood Hall", "Wedding halls", true), new(4, "Jasmine Studio", "Photography", true),
         new(5, "Malar Bridal Studio", "Bridal makeup", true),
         new(6, "Nila Caterers", "Catering", true)],
        [new(1, 1, "Lotus Court", "Deluxe double", 6, 2400), new(2, 2, "Nila Residency", "Family suite", 3, 3600)],
        [new(1001, 1, "Guest A", Today, Today.AddDays(2), 2400, "Confirmed"),
         new(1002, 2, "Guest B", Today.AddDays(1), Today.AddDays(3), 3600, "Pending")])
    {
        Requests =
        [
            new(1, "flowers", "Guest C", Today, "Two wedding garlands · Pickup at 9 am", 1800),
            new(2, "tours", "Guest D", Today.AddDays(1), "Station pickup · 4 passengers", 900, "Confirmed"),
            new(3, "halls", "Guest E", Today.AddDays(7), "Morning ceremony · 120 guests", 25000),
            new(4, "makeup", "Guest F", Today.AddDays(5), "Bridal styling · 6 am", 4500),
            new(5, "photography", "Guest G", Today.AddDays(3), "Wedding portraits · 2 hours", 6500),
            new(6, "catering", "Guest H", Today.AddDays(2), "Vegetarian lunch · 80 guests", 16000)
        ]
    };

    public int Remaining(Room room, DateOnly start, DateOnly end)
    {
        var count = room.Quantity;
        for (var night = start; night < end && count > 0; night = night.AddDays(1))
            count = Math.Min(count, Available(room, night));
        return count;
    }

    public int Available(Room room, DateOnly date) => Closed(room.VendorId, date) ? 0 : room.Quantity - Stays.Count(s =>
        s.RoomId == room.Id && s.Status == "Confirmed" && s.Arrival <= date && date < s.Departure);
}

// All demo writes are serialized and revalidated against the latest snapshot.
public sealed partial class DemoStore(string path, InHouseServices operations, DemoDatabase? database = null)
{
    public InHouseServices Operations => operations;
    public static IReadOnlyList<string> ExternalServices { get; } =
        DemoService.All.Select(s => s.VendorCategory).OfType<string>().ToArray();

    public bool IsExternal(Vendor vendor) => ExternalServices.Contains(vendor.Service) && !operations.IsOperator(vendor.Name);

    private readonly Lock gate = new();
    private DemoData data = database != null ? database.Load<DemoData>("business") : File.Exists(path)
        ? JsonSerializer.Deserialize<DemoData>(File.ReadAllText(path)) ?? throw new InvalidDataException()
        : DemoData.Sample();

    public DemoData Read() { lock (gate) return data with { VendorLogins = [], Customers = [], CustomerBookings = [] }; }

    private void Save(DemoData next)
    {
        if (database != null)
        {
            database.Save("business", next);
            data = next;
            return;
        }
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        using (var stream = new FileStream(path + ".tmp", FileMode.Create, FileAccess.Write, FileShare.None))
        {
            if (!OperatingSystem.IsWindows()) File.SetUnixFileMode(path + ".tmp", UnixFileMode.UserRead | UnixFileMode.UserWrite);
            JsonSerializer.Serialize(stream, next);
        }
        File.Move(path + ".tmp", path, true);
        data = next;
    }

    public string CustomerRequest(DemoService service, IFormCollection form)
    {
        if (form.Keys.Any(k => k is "rate" or "paid" or "status" or "action")) return "invalid";
        if (service.Key == "stays") return Apply("request", form);

        if (service.Key != "flowers") return "invalid";
        var customer = form["name"].ToString().Trim();
        var details = form["details"].ToString().Trim();
        if (customer.Length is 0 or > 80 || details.Length is 0 or > 250
            || !DateOnly.TryParseExact(form["day"], "yyyy-MM-dd", CultureInfo.InvariantCulture,
                DateTimeStyles.None, out var day) || day < DemoData.Today) return "invalid";

        lock (gate)
        {
            var listing = FindListing(service, form["listing"].ToString(), day);
            if (listing == null) return "invalid";
            // Legacy free-text requests cannot capture a fixed order or an installation.
            if (service.Key == "flowers" && FlowerProduct.All.Any(p => p.Title == listing.Title && (p.OnSite || p.Price > 0)))
                return "invalid";
            if (listing.VendorId == null) details = $"{listing.Title} · {details}";
            if (details.Length > 250) return "invalid";
            // A zero total means staff must supply a quote before confirmation.
            Save(data with { Requests = [.. data.Requests, new(data.Requests.Length + 1,
                service.Key, customer, day, details, 0, VendorId: listing.VendorId)] });
            return "saved";
        }
    }

    // Called under the store lock. Service assignments stay fixed for existing bookings.
    private string ManageVendor(string action, int id, Func<string, string> field, VendorLogin? login = null, Guid? staff = null)
    {
        if (UsesPostgres && staff == null) return "forbidden";
        var vendors = data.Vendors;
        var current = vendors.FirstOrDefault(v => v.Id == id && IsExternal(v));
        if (action != "vendor" && current == null) return "invalid";
        var reason = action == "pause" ? field("reason") : "";
        Vendor next;
        switch (action)
        {
            case "vendor" or "profile":
                var name = field("name");
                var phone = field("phone");
                var email = field("email");
                var contact = field("contact");
                if (name.Length is 0 or > 80 || operations.IsOperator(name) || contact.Length > 80
                    || phone.Length > 25 || email.Length > 150
                    || (phone.Length > 0 && (phone.Count(char.IsAsciiDigit) is < 7 or > 15
                        || phone.Any(c => !char.IsAsciiDigit(c) && !"+- ()".Contains(c))))
                    || (email.Length > 0 && (!System.Net.Mail.MailAddress.TryCreate(email, out var address)
                        || address.Address != email))) return "invalid";
                if (vendors.Any(v => (action == "vendor" || v.Id != id)
                    && v.Name.Equals(name, StringComparison.OrdinalIgnoreCase))) return "duplicate";
                if (action == "vendor")
                {
                    if (!ExternalServices.Contains(field("service"))) return "invalid";
                    current = new(vendors.Length + 1, name, field("service"), false) { NeedsListing = login != null };
                }
                next = current! with { Name = name, Phone = phone, Email = email, Contact = contact };
                break;
            case "approve" when current?.Status == "Pending":
                next = current with { Approved = true };
                break;
            case "pause" when current?.Status == "Approved" && reason.Length is > 0 and <= 200:
                next = current with { Approved = false, Paused = true };
                break;
            case "resume" when current?.Status == "Paused":
                next = current with { Approved = true, Paused = false };
                break;
            default:
                return "invalid";
        }

        var change = new VendorChange(DateTimeOffset.UtcNow, action, reason);
        if (database != null)
        {
            var (result, updated) = database.EditVendor(staff!.Value, data, next, change, field("revision"));
            if (updated != null) data = updated;
            return result;
        }
        next = next with { History = [.. next.History, change] };
        var logins = login != null ? data.VendorLogins.Append(login).ToArray() : data.VendorLogins;
        if (action == "pause")
            logins = logins.Select(l => l.VendorId == id ? l with { Version = Guid.NewGuid() } : l).ToArray();
        Save(data with { VendorLogins = logins, Vendors = action == "vendor" ? [.. vendors, next]
            : vendors.Select(v => v.Id == id ? next : v).ToArray() });
        return "saved";
    }

    private string Apply(string action, IFormCollection form, Vendor? actingVendor = null)
    {
        string Field(string key) => form[key].ToString().Trim();
        int Number(string key) => int.TryParse(Field(key), NumberStyles.None, CultureInfo.InvariantCulture, out var n) ? n : 0;
        var id = Number("id");
        var name = Field("name");
        var rate = Number("rate");
        var quantity = Number("quantity");
        lock (gate)
        {
            var vendors = data.Vendors;
            Vendor[] WithDecision(string reference)
            {
                if (actingVendor == null) return vendors;
                var change = new VendorChange(DateTimeOffset.UtcNow, action switch
                {
                    "service-quote" => "Vendor quoted",
                    "confirm" or "service-confirm" => "Vendor accepted",
                    _ => "Vendor declined"
                }, reference);
                return vendors.Select(v => v.Id == actingVendor.Id ? v with { History = [.. v.History, change] } : v).ToArray();
            }
            var rooms = data.Rooms;
            var stays = data.Stays;
            if (action is "trip-stage" or "flower-stage" or "photo-stage" or "catering-stage" &&
                data.Requests.Any(r => r.Id == id && r.Review is { Declined: false })) return "invalid";
            switch (action)
            {
                case "vendor-login" or "listing-approve" or "listing-return":
                    return ReviewOffer(action, id, key => key == "password" ? form[key].ToString() : Field(key));
                case "vendor" or "profile" or "approve" or "pause" or "resume":
                    return ManageVendor(action, id, Field);
                case "room" when name.Length is > 0 and <= 80 && Field("type").Length is > 0 and <= 60
                    && quantity is > 0 and <= 1000 && rate is > 0 and <= 1000000
                    && vendors.Any(v => v.Id == id && IsExternal(v) && v.Listed && v.Service == "Accommodation"):
                    if (rooms.Any(r => r.Property.Equals(name, StringComparison.OrdinalIgnoreCase)
                        && r.Type.Equals(Field("type"), StringComparison.OrdinalIgnoreCase))) return "duplicate";
                    Save(data with { Rooms = [.. rooms, new(rooms.Length + 1, id, name, Field("type"), quantity, rate)] });
                    break;
                case "rate" when rate is > 0 and <= 1000000 && rooms.Any(r => r.Id == id):
                    Save(data with { Rooms = rooms.Select(r => r.Id == id ? r with { Rate = rate } : r).ToArray() });
                    break;
                case "request" when name.Length is > 0 and <= 80 && rooms.FirstOrDefault(r => r.Id == id) is Room room:
                    if (!vendors.Any(v => v.Id == room.VendorId && v.Listed && IsExternal(v)
                        && v.Service == "Accommodation")) return "invalid";
                    if (!DateOnly.TryParseExact(Field("arrival"), "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var start)
                        || !DateOnly.TryParseExact(Field("departure"), "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var end)
                        || start < DemoData.Today || end <= start || end.DayNumber - start.DayNumber > 365) return "dates";
                    if (data.Remaining(room, start, end) <= 0) return "sold-out";
                    Save(data with { Stays = [.. stays, new(1001 + stays.Length, id, name, start, end, room.Rate, "Pending")] });
                    break;
                case "keep" when stays.FirstOrDefault(s => s.Id == id && s.Status != "Cancelled") is { Review.Declined: false } retained:
                    Save(data with { Stays = stays.Select(s => s.Id == id ? retained with
                        { Review = retained.Review with { Declined = true } } : s).ToArray() });
                    break;
                case "confirm" or "cancel" or "paid" when stays.FirstOrDefault(s => s.Id == id) is Stay stay:
                    if (stay.Review is { Declined: false } && action != "cancel") return "invalid";
                    if (stay.Paid || stay.Status == "Cancelled") return "invalid";
                    if (action == "confirm")
                    {
                        if (stay.Status != "Pending") return "invalid";
                        var target = rooms.Single(r => r.Id == stay.RoomId);
                        if (!vendors.Any(v => v.Id == target.VendorId && v.Listed && IsExternal(v)
                            && v.Service == "Accommodation")) return "invalid";
                        for (var day = stay.Arrival; day < stay.Departure; day = day.AddDays(1))
                            if (data.Available(target, day) <= 0) return "full";
                    }
                    if (action == "paid" && stay.Status != "Confirmed") return "invalid";
                    var updated = action == "paid" ? stay with { Paid = true }
                        : stay with { Status = action == "cancel" ? "Cancelled" : "Confirmed" };
                    Save(data with { Vendors = WithDecision(stay.Reference), Stays = stays.Select(s => s.Id == id ? updated : s).ToArray() });
                    break;
                case "catering-request" when name.Length is > 0 and <= 80:
                    if (!DateOnly.TryParseExact(Field("day"), "yyyy-MM-dd", CultureInfo.InvariantCulture,
                        DateTimeStyles.None, out var mealDay) || CateringItem(form, mealDay) is not { } meal) return "invalid";
                    if (!data.CanCater(meal.VendorId!.Value, mealDay, meal.Catering)) return "catering-busy";
                    Save(data with { Requests = [.. data.Requests, new(data.Requests.Length + 1,
                        "catering", name, mealDay, meal.Details, meal.Rate, VendorId: meal.VendorId, Catering: meal.Catering)] });
                    break;
                case "catering-stage" when data.Requests.FirstOrDefault(r => r.Id == id && r.Service == "catering"
                    && r.Status == "Confirmed") is { Catering: { } catering } eventOrder:
                    if (catering.Next() is not string nextStage || Field("stage") != nextStage) return "invalid";
                    Save(data with { Requests = data.Requests.Select(r => r.Id == eventOrder.Id
                        ? r with { Catering = catering with { Stage = nextStage } } : r).ToArray() });
                    break;
                case "photo-request" when name.Length is > 0 and <= 80:
                    if (!DateOnly.TryParseExact(Field("day"), "yyyy-MM-dd", CultureInfo.InvariantCulture,
                        DateTimeStyles.None, out var photoDay) || PhotographyItem(form, photoDay) is not { } photo) return "invalid";
                    if (!data.StudioFree(photo.VendorId!.Value, photoDay, photo.Shoot)) return "studio-busy";
                    Save(data with { Requests = [.. data.Requests, new(data.Requests.Length + 1,
                        "photography", name, photoDay, photo.Details, photo.Rate, VendorId: photo.VendorId, Shoot: photo.Shoot)] });
                    break;
                case "photo-stage" when data.Requests.FirstOrDefault(r => r.Id == id && r.Service == "photography"
                    && r.Status == "Confirmed") is { Shoot: { } shoot } booking:
                    if (shoot.Next() is not string stepName || Field("stage") != stepName) return "invalid";
                    Save(data with { Requests = data.Requests.Select(r => r.Id == booking.Id
                        ? r with { Shoot = shoot with { Stage = stepName } } : r).ToArray() });
                    break;
                case "makeup-request" when name.Length is > 0 and <= 80:
                    if (!DateOnly.TryParseExact(Field("day"), "yyyy-MM-dd", CultureInfo.InvariantCulture,
                        DateTimeStyles.None, out var makeupDay) || MakeupItem(form, makeupDay) is not { } makeup) return "invalid";
                    if (!data.ArtistFree(makeup.VendorId!.Value, makeupDay, makeup.Makeup)) return "makeup-busy";
                    Save(data with { Requests = [.. data.Requests, new(data.Requests.Length + 1,
                        "makeup", name, makeupDay, makeup.Details, makeup.Rate, VendorId: makeup.VendorId, Makeup: makeup.Makeup)] });
                    break;
                case "hall-request" when name.Length is > 0 and <= 80:
                    if (!DateOnly.TryParseExact(Field("day"), "yyyy-MM-dd", CultureInfo.InvariantCulture,
                        DateTimeStyles.None, out var hallDay) || HallItem(form, hallDay) is not { } hall) return "invalid";
                    if (!data.HallFree(hall.VendorId!.Value, hallDay, hall.Reservation!.Slot)) return "hall-busy";
                    Save(data with { Requests = [.. data.Requests, new(data.Requests.Length + 1,
                        "halls", name, hallDay, hall.Details, hall.Rate, VendorId: hall.VendorId, Reservation: hall.Reservation)] });
                    break;
                case "service-request" when name.Length is > 0 and <= 80 && rate is > 0 and <= 10000000
                    && Field("details").Length is > 0 and <= 250
                    && DemoService.All.Any(s => s.Key == Field("service") && s.Key is ("flowers" or "tours")):
                    if (!DateOnly.TryParseExact(Field("day"), "yyyy-MM-dd", CultureInfo.InvariantCulture,
                        DateTimeStyles.None, out var serviceDay) || serviceDay < DemoData.Today) return "service-date";
                    var selected = DemoService.All.Single(s => s.Key == Field("service"));
                    int? preferred = null;
                    if (Field("vendor").Length > 0)
                    {
                        preferred = Number("vendor");
                        if (!vendors.Any(v => v.Id == preferred && IsExternal(v) && v.Listed
                            && v.Service == selected.VendorCategory)) return "invalid";
                    }
                    Save(data with { Requests = [.. data.Requests, new(data.Requests.Length + 1,
                        Field("service"), name, serviceDay, Field("details"), rate, VendorId: preferred)] });
                    break;
                case "fleet-add" or "fleet-pause" or "fleet-resume":
                    return ManageFleet(action, name, Field("kind"));
                case "trip-request" when name.Length is > 0 and <= 80:
                    var tour = Tour.All.FirstOrDefault(t => t.Slug == Field("package"));
                    if (tour == null || !DateOnly.TryParseExact(Field("day"), "yyyy-MM-dd", CultureInfo.InvariantCulture,
                        DateTimeStyles.None, out var tripDay) || Trip.Parse(form, tour, tripDay) is not { } trip) return "invalid";
                    Save(data with { Requests = [.. data.Requests, new(data.Requests.Length + 1, "tours", name,
                        tripDay, $"{tour.Title} · {trip.Summary()}", tour.Fare, Trip: trip)] });
                    break;
                case "trip-stage" when data.Requests.FirstOrDefault(r => r.Id == id && r.Service == "tours"
                    && r.Status == "Confirmed") is { Trip: { } journey } ride:
                    if (journey.Next() is not string step || Field("stage") != step) return "invalid";
                    Save(data with { Requests = data.Requests.Select(r => r.Id == ride.Id
                        ? r with { Trip = journey with { Stage = step } } : r).ToArray() });
                    break;
                case "flower-request" when name.Length is > 0 and <= 80:
                    var product = FlowerProduct.All.FirstOrDefault(p => p.Slug == Field("product"));
                    if (product == null || !DateOnly.TryParseExact(Field("day"), "yyyy-MM-dd", CultureInfo.InvariantCulture,
                        DateTimeStyles.None, out var flowerDay) || FlowerOrder.Parse(form, product, flowerDay) is not { } order)
                        return "invalid";
                    Save(data with { Requests = [.. data.Requests, new(data.Requests.Length + 1, "flowers", name,
                        flowerDay, $"{product.Title} · {order.Summary()}", product.Price * order.Quantity, Flowers: order)] });
                    break;
                case "flower-stage" when data.Requests.FirstOrDefault(r => r.Id == id && r.Service == "flowers"
                    && r.Status == "Confirmed" && r.Flowers != null) is ServiceRequest floral:
                    var flowers = floral.Flowers!;
                    if (flowers.NextStage() is not string stage || Field("stage") != stage) return "invalid";
                    var changed = floral with { Flowers = flowers with { Stage = stage } };
                    Save(data with { Requests = data.Requests.Select(r => r.Id == id ? changed : r).ToArray() });
                    break;
                case "service-keep" when data.Requests.FirstOrDefault(r => r.Id == id && r.Status != "Cancelled")
                    is { Review.Declined: false } kept:
                    Save(data with { Requests = data.Requests.Select(r => r.Id == id ? kept with
                        { Review = kept.Review with { Declined = true } } : r).ToArray() });
                    break;
                case "service-quote" when data.Requests.FirstOrDefault(r => r.Id == id)
                    is { Quote: "Needed", Status: "Pending", Paid: false, Total: 0 } enquiry:
                    if (rate is <= 0 or > 10000000 || enquiry.Review is { Declined: false } || enquiry.Day < DemoData.Today ||
                        enquiry.VendorId is int supplier && !vendors.Any(v => v.Id == supplier && v.Listed && IsExternal(v)))
                        return "invalid";
                    Save(data with { Vendors = WithDecision($"SR-{id:0000}"), Requests = data.Requests.Select(r =>
                        r.Id == id ? r with { Quote = "Offered", Total = rate } : r).ToArray() });
                    break;
                case "service-confirm" or "service-cancel" or "service-paid"
                    when data.Requests.FirstOrDefault(r => r.Id == id) is ServiceRequest request:
                    if (request.Review is { Declined: false } && action != "service-cancel") return "invalid";
                    if (action == "service-confirm" && request.Quote is "Needed" or "Offered") return "invalid";
                    if (action == "service-cancel" && request.Flowers?.Stage is "Delivered" or "Collected" or "Completed") return "invalid";
                    if (action == "service-cancel" && request.Catering is { Stage: not "Scheduled" }) return "invalid";
                    if (action == "service-cancel" && request.Shoot is { Stage: not "Scheduled" }) return "invalid";
                    if (action == "service-cancel" && request.Trip is { Stage: not "Scheduled" }) return "invalid";
                    if (request.Paid || request.Status == "Cancelled") return "invalid";
                    var next = request;
                    if (action == "service-confirm")
                    {
                        if (request.Status != "Pending") return "invalid";
                        if (request.Trip is { } route)
                        {
                            if (!route.Future()) return "service-date";
                            if (!data.AvailableFor(route, route.Vehicle).Any(m => m.Name == Field("car"))
                                || !data.AvailableFor(route, "Driver").Any(m => m.Name == Field("driver"))) return "busy";
                            next = next with { Trip = route with { Car = Field("car"), Driver = Field("driver") } };
                        }
                        if (request.Total == 0)
                        {
                            if (rate is <= 0 or > 10000000) return "invalid";
                            next = next with { Total = rate };
                        }
                        var category = DemoService.All.Single(s => s.Key == request.Service).VendorCategory;
                        if (category != null)
                        {
                            var provider = vendors.FirstOrDefault(v => v.Id == Number("vendor") && v.Listed
                                && v.Service == category && IsExternal(v));
                            if (provider == null || request.VendorId != null && request.VendorId != provider.Id) return "invalid";
                            if (data.Closed(provider.Id, request.Day)) return "unavailable";
                            if (request.Service == "catering" && !data.CanCater(provider.Id, request.Day, request.Catering))
                                return "catering-busy";
                            if (request.Service == "photography" && !data.StudioFree(provider.Id, request.Day, request.Shoot))
                                return "studio-busy";
                            if (request.Service == "makeup" && !data.ArtistFree(provider.Id, request.Day, request.Makeup))
                                return "makeup-busy";
                            if (request.Service == "halls" &&
                                !data.HallFree(provider.Id, request.Day, request.Reservation?.Slot ?? "Full day"))
                                return "hall-busy";
                            next = next with { VendorId = provider.Id };
                        }
                        next = next with { Status = "Confirmed" };
                    }
                    else if (action == "service-paid")
                    {
                        if (request.Status != "Confirmed") return "invalid";
                        next = next with { Paid = true };
                    }
                    else next = next with { Status = "Cancelled" };
                    Save(data with { Vendors = WithDecision($"SR-{id:0000}"), Requests = data.Requests.Select(r => r.Id == id ? next : r).ToArray() });
                    break;
                case "reset" when Field("reset") == "yes":
                    Save(DemoData.Sample());
                    codes.Clear();
                    break;
                default: return "invalid";
            }
            return "saved";
        }
    }
}
