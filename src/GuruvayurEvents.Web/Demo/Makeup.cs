using System.Globalization;

namespace GuruvayurEvents.Web.Demo;

public record StylingOption(string Key, string Name, string Description, int Minutes, int Price);

public record MakeupAppointment(TimeOnly Start, int Minutes, string Package, string[] Extras, string Venue)
{
    public static readonly StylingOption[] Packages =
    [
        new("classic", "Kerala bridal", "Natural finish, eye makeup and a traditional bun", 120, 4500),
        new("hd", "HD bridal", "Long-wear base, defined eyes and custom hair styling", 180, 7500),
        new("reception", "Reception", "Evening makeup and soft waves", 90, 3500),
        new("custom", "Custom look", "Describe your look for a tailored quotation", 180, 0)
    ];
    public static readonly StylingOption[] AddOns =
    [
        new("drape", "Saree draping", "Pleating and pinning", 30, 600),
        new("flowers", "Floral hair styling", "Jasmine hair adornment", 30, 800)
    ];
    public static readonly TimeOnly[] Starts = Enumerable.Range(4, 16).Select(h => new TimeOnly(h, 0)).ToArray();
    public static MakeupAppointment Create(TimeOnly start, StylingOption package, StylingOption[] extras, string venue) =>
        new(start, package.Minutes + extras.Sum(a => a.Minutes), package.Key, extras.Select(a => a.Key).ToArray(), venue);
    public static int Price(StylingOption package, StylingOption[] extras, Vendor artist) =>
        package.Price == 0 ? 0 : artist.Price(package.Key, package.Price) + extras.Sum(a => a.Price);
    public bool WithinHours() => Starts.Contains(Start) && End <= new TimeOnly(21, 0);
    public TimeOnly End => Start.AddMinutes(Minutes);
    public bool Overlaps(MakeupAppointment other) => Start < other.End && other.Start < End;

    public static string Specialty(int id) => (id % 3) switch
    {
        0 => "Traditional Kerala looks and jasmine buns",
        1 => "Natural bridal makeup and soft waves",
        _ => "HD bridal looks and evening styling"
    };
}

public partial record DemoData
{
    // A legacy free-text request has no reliable start or duration. Reserve the entire day.
    public bool ArtistFree(int id, DateOnly day, MakeupAppointment? appointment)
    {
        var now = DateTime.UtcNow.AddMinutes(330);
        if (Closed(id, day) || day < DateOnly.FromDateTime(now) || appointment != null && day.ToDateTime(appointment.Start) <= now)
            return false;
        return !Requests.Any(r => r.Service == "makeup" && r.VendorId == id && r.Day == day &&
            r.Status == "Confirmed" && (appointment == null || r.Makeup == null || appointment.Overlaps(r.Makeup)));
    }
}

public sealed partial class DemoStore
{
    private BasketItem? MakeupItem(IFormCollection form, DateOnly day)
    {
        if (!int.TryParse(form["vendor"], CultureInfo.InvariantCulture, out var id) ||
            !TimeOnly.TryParseExact(form["time"], "HH:mm", CultureInfo.InvariantCulture, DateTimeStyles.None, out var start)) return null;
        var artist = data.Vendors.FirstOrDefault(v => v.Id == id && v.Service == "Bridal makeup" && v.Listed && IsExternal(v));
        var package = MakeupAppointment.Packages.FirstOrDefault(p => p.Key == form["package"].ToString());
        var extras = MakeupAppointment.AddOns.Where(a => form["extra"].Contains(a.Key)).ToArray();
        var venue = form["venue"].ToString().Trim();
        var notes = form["details"].ToString().Trim();
        if (artist == null || package == null || extras.Length != form["extra"].Count ||
            venue.Length is 0 or > 100 || notes.Length > 160 || package.Price == 0 && notes.Length == 0) return null;
        var appointment = MakeupAppointment.Create(start, package, extras, venue);
        if (!appointment.WithinHours()) return null;
        var rate = MakeupAppointment.Price(package, extras, artist);
        var details = $"{start:HH:mm}–{appointment.End:HH:mm} IST · {package.Name}";
        foreach (var extra in extras) details += " + " + extra.Name;
        details += " · " + venue;
        if (notes.Length > 0) details += " · " + notes;
        return new("makeup", artist.Name, day, details, id, Rate: rate, Makeup: appointment);
    }
}
