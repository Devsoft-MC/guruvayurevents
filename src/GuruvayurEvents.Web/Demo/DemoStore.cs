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
    public string Contact { get; init; } = "";
    public string Phone { get; init; } = "";
    public string Email { get; init; } = "";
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
    int Rate, string Status, bool Paid = false, string? Group = null, int Adults = 0, int Children = 0)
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
                stay.Total, stay.Status, stay.Paid, room.VendorId, stay.Group, stay.Adults, stay.Children);
        }
        foreach (var r in Requests)
            yield return new(r.Id, r.Service, r.Customer, r.Day, r.Details, r.Total, r.Status, r.Paid, r.VendorId, r.Group, Flowers: r.Flowers, Trip: r.Trip);
    }

    public static DateOnly Today => DateOnly.FromDateTime(DateTime.UtcNow.AddMinutes(330));

    public static DemoData Sample() => new(
        [new(1, "Lotus Court", "Accommodation", true), new(2, "Nila Residency", "Accommodation", true),
         new(3, "Sandalwood Hall", "Wedding halls", false), new(4, "Jasmine Studio", "Photography", false)],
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

    public int Available(Room room, DateOnly date) => room.Quantity - Stays.Count(s =>
        s.RoomId == room.Id && s.Status == "Confirmed" && s.Arrival <= date && date < s.Departure);
}

// All demo writes are serialized and revalidated against the latest snapshot.
public sealed partial class DemoStore(string path, InHouseServices operations)
{
    public InHouseServices Operations => operations;
    public static IReadOnlyList<string> ExternalServices { get; } =
        DemoService.All.Select(s => s.VendorCategory).OfType<string>().ToArray();

    public bool IsExternal(Vendor vendor) => ExternalServices.Contains(vendor.Service) && !operations.IsOperator(vendor.Name);

    private readonly Lock gate = new();
    private DemoData data = File.Exists(path)
        ? JsonSerializer.Deserialize<DemoData>(File.ReadAllText(path)) ?? throw new InvalidDataException()
        : DemoData.Sample();

    public DemoData Read() { lock (gate) return data; }

    private void Save(DemoData next)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        File.WriteAllText(path + ".tmp", JsonSerializer.Serialize(next));
        File.Move(path + ".tmp", path, true);
        data = next;
    }

    public string CustomerRequest(DemoService service, IFormCollection form)
    {
        if (form.Keys.Any(k => k is "rate" or "paid" or "status" or "action")) return "invalid";
        if (service.Key == "stays") return Apply("request", form);

        if (service.Key == "tours") return "invalid";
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
    private string ManageVendor(string action, int id, Func<string, string> field)
    {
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
                    current = new(vendors.Length + 1, name, field("service"), false);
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
        next = next with { History = [.. next.History, change] };
        Save(data with { Vendors = action == "vendor" ? [.. vendors, next]
            : vendors.Select(v => v.Id == id ? next : v).ToArray() });
        return "saved";
    }

    public string Apply(string action, IFormCollection form)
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
            var rooms = data.Rooms;
            var stays = data.Stays;
            switch (action)
            {
                case "vendor" or "profile" or "approve" or "pause" or "resume":
                    return ManageVendor(action, id, Field);
                case "room" when name.Length is > 0 and <= 80 && Field("type").Length is > 0 and <= 60
                    && quantity is > 0 and <= 1000 && rate is > 0 and <= 1000000
                    && vendors.Any(v => v.Id == id && IsExternal(v) && v.Approved && v.Service == "Accommodation"):
                    if (rooms.Any(r => r.Property.Equals(name, StringComparison.OrdinalIgnoreCase)
                        && r.Type.Equals(Field("type"), StringComparison.OrdinalIgnoreCase))) return "duplicate";
                    Save(data with { Rooms = [.. rooms, new(rooms.Length + 1, id, name, Field("type"), quantity, rate)] });
                    break;
                case "rate" when rate is > 0 and <= 1000000 && rooms.Any(r => r.Id == id):
                    Save(data with { Rooms = rooms.Select(r => r.Id == id ? r with { Rate = rate } : r).ToArray() });
                    break;
                case "request" when name.Length is > 0 and <= 80 && rooms.FirstOrDefault(r => r.Id == id) is Room room:
                    if (!vendors.Any(v => v.Id == room.VendorId && v.Approved && IsExternal(v)
                        && v.Service == "Accommodation")) return "invalid";
                    if (!DateOnly.TryParseExact(Field("arrival"), "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var start)
                        || !DateOnly.TryParseExact(Field("departure"), "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var end)
                        || start < DemoData.Today || end <= start || end.DayNumber - start.DayNumber > 365) return "dates";
                    if (data.Remaining(room, start, end) <= 0) return "sold-out";
                    Save(data with { Stays = [.. stays, new(1001 + stays.Length, id, name, start, end, room.Rate, "Pending")] });
                    break;
                case "confirm" or "cancel" or "paid" when stays.FirstOrDefault(s => s.Id == id) is Stay stay:
                    if (stay.Paid || stay.Status == "Cancelled") return "invalid";
                    if (action == "confirm")
                    {
                        if (stay.Status != "Pending") return "invalid";
                        var target = rooms.Single(r => r.Id == stay.RoomId);
                        if (!vendors.Any(v => v.Id == target.VendorId && v.Approved && IsExternal(v)
                            && v.Service == "Accommodation")) return "invalid";
                        for (var day = stay.Arrival; day < stay.Departure; day = day.AddDays(1))
                            if (data.Available(target, day) <= 0) return "full";
                    }
                    if (action == "paid" && stay.Status != "Confirmed") return "invalid";
                    var updated = action == "paid" ? stay with { Paid = true }
                        : stay with { Status = action == "cancel" ? "Cancelled" : "Confirmed" };
                    Save(data with { Stays = stays.Select(s => s.Id == id ? updated : s).ToArray() });
                    break;
                case "service-request" when name.Length is > 0 and <= 80 && rate is > 0 and <= 10000000
                    && Field("details").Length is > 0 and <= 250
                    && DemoService.All.Any(s => s.Key == Field("service") && s.Key != "stays"):
                    if (!DateOnly.TryParseExact(Field("day"), "yyyy-MM-dd", CultureInfo.InvariantCulture,
                        DateTimeStyles.None, out var serviceDay) || serviceDay < DemoData.Today) return "service-date";
                    var selected = DemoService.All.Single(s => s.Key == Field("service"));
                    int? preferred = null;
                    if (Field("vendor").Length > 0)
                    {
                        preferred = Number("vendor");
                        if (!vendors.Any(v => v.Id == preferred && IsExternal(v) && v.Approved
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
                case "service-confirm" or "service-cancel" or "service-paid"
                    when data.Requests.FirstOrDefault(r => r.Id == id) is ServiceRequest request:
                    if (action == "service-cancel" && request.Flowers?.Stage is "Delivered" or "Collected" or "Completed") return "invalid";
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
                            var provider = vendors.FirstOrDefault(v => v.Id == Number("vendor") && v.Approved
                                && v.Service == category && IsExternal(v));
                            if (provider == null || request.VendorId != null && request.VendorId != provider.Id) return "invalid";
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
                    Save(data with { Requests = data.Requests.Select(r => r.Id == id ? next : r).ToArray() });
                    break;
                case "reset" when Field("reset") == "yes":
                    Save(DemoData.Sample());
                    break;
                default: return "invalid";
            }
            return "saved";
        }
    }
}
