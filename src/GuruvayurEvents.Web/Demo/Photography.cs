using System.Globalization;

namespace GuruvayurEvents.Web.Demo;

public record CoveragePackage(string Key, string Name, string Deliverables, int Hours, int Price, int Hourly)
{
    public static readonly CoveragePackage[] All =
    [
        new("portraits", "Couple portraits", "30 edited digital portraits", 2, 6500, 2000),
        new("wedding", "Wedding photography", "150 edited photos and a 20-page album", 4, 18000, 3000),
        new("film", "Wedding videography", "A 5-minute highlight film and ceremony recording", 4, 22000, 3500),
        new("combined", "Photo and film", "250 edited photos, a 30-page album and a 10-minute film", 6, 36000, 5000),
        new("custom", "Custom coverage", "Describe the shots, films and albums you need", 1, 0, 0)
    ];

    public int Total(int hours, Vendor? studio = null) => (studio?.Price(Key, Price) ?? Price) + (hours - Hours) * Hourly;
    public IEnumerable<int> Durations => Enumerable.Range(Hours, Price == 0 ? 12 : 5);
    public static IEnumerable<TimeOnly> Starts(int hours) =>
        Enumerable.Range(5, 23 - hours - 5 + 1).Select(h => new TimeOnly(h, 0));

    public static string Specialty(int id) => (id % 3) switch
    {
        0 => "Candid ceremonies and family portraits",
        1 => "Documentary wedding films and traditional photography",
        _ => "Outdoor portraits and cinematic highlights"
    };
}

public record PhotoShoot(TimeOnly Start, int Hours, string Package, string Venue, string Deliverables,
    string Stage = "Scheduled")
{
    public TimeOnly End => Start.AddHours(Hours);
    public bool Overlaps(PhotoShoot other) => Start < other.End && other.Start < End;
    public string? Next() => Stage switch
    {
        "Scheduled" => "Editing",
        "Editing" => "Ready for delivery",
        "Ready for delivery" => "Delivered",
        _ => null
    };
}

public partial record DemoData
{
    // One crew per studio. Older enquiries lack a reliable time range and occupy the day.
    public bool StudioFree(int id, DateOnly day, PhotoShoot? shoot)
    {
        var now = DateTime.UtcNow.AddMinutes(330);
        if (Closed(id, day) || day < DateOnly.FromDateTime(now) || shoot != null && day.ToDateTime(shoot.Start) <= now) return false;
        return !Requests.Any(r => r.Service == "photography" && r.VendorId == id && r.Day == day &&
            r.Status == "Confirmed" && (shoot == null || r.Shoot == null || shoot.Overlaps(r.Shoot)));
    }
}

public sealed partial class DemoStore
{
    private BasketItem? PhotographyItem(IFormCollection form, DateOnly day)
    {
        if (!int.TryParse(form["vendor"], CultureInfo.InvariantCulture, out var id) ||
            !int.TryParse(form["hours"], CultureInfo.InvariantCulture, out var hours) ||
            !TimeOnly.TryParseExact(form["time"], "HH:mm", CultureInfo.InvariantCulture, DateTimeStyles.None, out var start))
            return null;
        var studio = data.Vendors.FirstOrDefault(v => v.Id == id && v.Service == "Photography" && v.Listed && IsExternal(v));
        var package = CoveragePackage.All.FirstOrDefault(p => p.Key == form["package"].ToString());
        var venue = form["venue"].ToString().Trim();
        var notes = form["details"].ToString().Trim();
        if (studio == null || package == null || !package.Durations.Contains(hours) ||
            !CoveragePackage.Starts(hours).Contains(start) || venue.Length is 0 or > 100 ||
            notes.Length > 200 || package.Price == 0 && notes.Length == 0) return null;
        var shoot = new PhotoShoot(start, hours, package.Key, venue, package.Price == 0 ? notes : package.Deliverables);
        var details = $"{start:HH:mm}–{shoot.End:HH:mm} IST · {package.Name} · {venue} · {shoot.Deliverables}";
        if (package.Price != 0 && notes.Length > 0) details += " · " + notes;
        return new("photography", studio.Name, day, details, id, Rate: package.Total(hours, studio), Shoot: shoot);
    }
}
