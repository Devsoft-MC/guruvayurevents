using System.Globalization;

namespace GuruvayurEvents.Web.Demo;

public record TourCategory(string Key, string Name, int Photo, string Description)
{
    public static readonly TourCategory[] All =
    [
        new("airport", "Airport Transfers", 4, "Cochin and Calicut airport connections"),
        new("rail", "Railway Station Pickup & Drop", 5, "Guruvayur and Thrissur stations"),
        new("local", "Local Taxi Services", 6, "Short rides and half-day hire"),
        new("temples", "Temple & Pilgrimage Tours", 7, "Temple visits and family pilgrimages"),
        new("sightseeing", "Sightseeing Packages", 8, "Munnar tea hills and Mysuru heritage"),
        new("wedding", "Wedding Transportation", 9, "Bridal cars and guest shuttles"),
        new("groups", "Group Travel & Mini Buses", 10, "Private vans and minibuses"),
        new("custom", "Custom Tour Packages", 11, "Backwater escapes and tailor-made routes")
    ];
}

public record VehicleType(string Name, int Seats, int Bags, int Photo)
{
    public static readonly VehicleType[] All =
    [
        new("Sedan", 4, 2, 1), new("MPV", 6, 4, 3), new("Van", 12, 8, 2), new("Minibus", 18, 12, 10)
    ];
}

public record Tour(string Slug, string Category, string Title, string Route, string Vehicle, int Hours, int Fare = 0, int? Photo = null)
{
    public VehicleType Type => VehicleType.All.Single(v => v.Name == Vehicle);
    public TourCategory Group => TourCategory.All.Single(c => c.Key == Category);
    public string Image => $"/demo/tours-{Photo ?? Group.Photo}.jpg";
    public string Action => Fare == 0 ? "Request Quotation" : "Book Now";
    public static readonly Tour[] All =
    [
        new("cochin", "airport", "Cochin airport transfer", "Guruvayur ↔ Cochin airport · One way", "Sedan", 3, 2800),
        new("calicut", "airport", "Calicut airport transfer", "Guruvayur ↔ Calicut airport · One way", "MPV", 4),
        new("station", "rail", "Guruvayur station transfer", "Guruvayur railway station ↔ Local hotel · One way", "Sedan", 1, 450),
        new("thrissur", "rail", "Thrissur station transfer", "Thrissur station ↔ Guruvayur · One way", "MPV", 2, 1600),
        new("taxi", "local", "Guruvayur taxi", "One pickup and drop within Guruvayur", "Sedan", 1),
        new("half-day", "local", "Half-day family ride", "Local errands and stops around Guruvayur", "MPV", 4),
        new("darshan", "temples", "Guruvayur & Mammiyur", "Hotel pickup, two temple stops and return", "Sedan", 4, 1400),
        new("pilgrimage", "temples", "Family pilgrimage", "Guruvayur to Thriprayar and Kodungallur with return", "Van", 10),
        new("munnar", "sightseeing", "Munnar tea country", "Two days from Guruvayur with tea garden and valley stops", "MPV", 48),
        new("mysuru", "sightseeing", "Mysuru heritage tour", "Three days from Guruvayur including the palace and gardens", "MPV", 72, Photo: 12),
        new("bridal", "wedding", "Bridal car", "Hotel, ceremony and reception venue transfers", "Sedan", 6),
        new("shuttle", "wedding", "Wedding guest shuttle", "Multiple hotel pickups and venue returns", "Minibus", 8, Photo: 10),
        new("family", "groups", "Family van hire", "A private van for a full day of group travel", "Van", 12, Photo: 2),
        new("minibus", "groups", "Private minibus", "Day hire for groups and organised visits", "Minibus", 12),
        new("backwaters", "custom", "Backwater getaway", "Plan a two-day route around Alappuzha and Kumarakom", "MPV", 48),
        new("itinerary", "custom", "Design your own day trip", "Choose the towns, stops and return point for your group", "Van", 12, Photo: 8)
    ];
}

public record Trip(string Package, DateTime Start, DateTime End, string Vehicle, int Passengers, int Bags,
    string Pickup, string Drop, string Notes, string? Car = null, string? Driver = null, string Stage = "Scheduled")
{
    public string Summary() => $"{Start:HH:mm} IST – {End:dd MMM HH:mm} IST · {Pickup} → {Drop} · {Vehicle} · {Passengers} passengers · {Bags} bags"
        + (Notes.Length == 0 ? "" : $" · {Notes}");
    public string? Next() => Stage switch { "Scheduled" => "In progress", "In progress" => "Completed", _ => null };
    public bool Future() => Start > DateTime.UtcNow.AddMinutes(330);

    public static Trip? Parse(IFormCollection form, Tour tour, DateOnly day)
    {
        string Field(string key) => form[key].ToString().Trim();
        int Count(string key) => int.TryParse(Field(key), NumberStyles.None, CultureInfo.InvariantCulture, out var n) ? n : -1;
        var people = Count("passengers");
        var bags = Count("bags");
        if (people < 1 || people > tour.Type.Seats || bags < 0 || bags > tour.Type.Bags
            || Field("pickup").Length is 0 or > 120 || Field("drop").Length is 0 or > 120
            || Field("details").Length > 200 || day > DateOnly.MaxValue.AddDays(-4)
            || !TimeOnly.TryParseExact(Field("time"), "HH:mm", CultureInfo.InvariantCulture, DateTimeStyles.None, out var time)
            || time.ToString("HH:mm", CultureInfo.InvariantCulture) != Field("time"))
            return null;
        var start = day.ToDateTime(time);
        var trip = new Trip(tour.Slug, start, start.AddHours(tour.Hours), tour.Vehicle, people, bags,
            Field("pickup"), Field("drop"), Field("details"));
        return trip.Future() ? trip : null;
    }
}

public record FleetMember(string Name, string Kind, bool Active = true);

public partial record DemoData
{
    public FleetMember[] Fleet { get; init; } =
    [
        new("Sedan 01", "Sedan"), new("MPV 01", "MPV"), new("Van 01", "Van"), new("Mini 01", "Minibus"),
        new("Driver A", "Driver"), new("Driver B", "Driver"), new("Driver C", "Driver")
    ];

    public IEnumerable<FleetMember> AvailableFor(Trip trip, string kind) =>
        Fleet.Where(m => m.Active && m.Kind == kind && !Requests.Any(r =>
            r.Status == "Confirmed" && r.Trip is { Stage: not "Completed" } other
            && other.Start < trip.End && trip.Start < other.End && (other.Car == m.Name || other.Driver == m.Name)));
}

public sealed partial class DemoStore
{
    private string ManageFleet(string action, string name, string kind)
    {
        var member = data.Fleet.FirstOrDefault(m => m.Name.Equals(name, StringComparison.OrdinalIgnoreCase));
        if (action == "fleet-add")
        {
            if (member != null) return "duplicate";
            if (name.Length is 0 or > 50 || (kind != "Driver" && !VehicleType.All.Any(v => v.Name == kind))) return "invalid";
            Save(data with { Fleet = [.. data.Fleet, new(name, kind)] });
        }
        else
        {
            if (member == null || member.Active != (action == "fleet-pause")) return "invalid";
            if (data.Requests.Any(r => r.Status == "Confirmed" && r.Trip is { Stage: not "Completed" } t
                && (t.Car == member.Name || t.Driver == member.Name))) return "busy";
            Save(data with { Fleet = data.Fleet.Select(m => m == member ? m with { Active = !m.Active } : m).ToArray() });
        }
        return "saved";
    }
}
