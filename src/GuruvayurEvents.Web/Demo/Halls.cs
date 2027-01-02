using System.Globalization;

namespace GuruvayurEvents.Web.Demo;

// One illustrative venue per approved hall operator. Keep its profile stable across renames.
public record Hall(Vendor Vendor, int Capacity, string Amenities, int Rate, int Photo)
{
    public static Hall For(Vendor vendor) => (vendor.Id % 3) switch
    {
        0 => new(vendor, 300, "Air conditioning · Dining hall · Bridal suite · Parking", 25000, 1),
        1 => new(vendor, 150, "Garden courtyard · Dining area · Changing rooms", 18000, 2),
        _ => new(vendor, 600, "Air conditioning · Stage lighting · Lift · Covered parking", 42000, 3)
    };

    public int Price(string slot) => slot switch
    {
        "Morning" => Vendor.Price("morning", Rate),
        "Evening" => Vendor.Price("evening", Rate + 5000),
        "Full day" => Vendor.Price("full", Rate * 2),
        _ => 0
    };
}

public record HallReservation(string Slot, int Guests)
{
    public static readonly string[] Slots = ["Morning", "Evening", "Full day"];
    public static string Hours(string slot) => slot switch
    {
        "Morning" => "06:00–13:00",
        "Evening" => "16:00–22:00",
        _ => "06:00–22:00"
    };

    public static bool Overlaps(string left, string right) =>
        left == right || left == "Full day" || right == "Full day";
}

public partial record DemoData
{
    public bool HallFree(int vendor, DateOnly day, string slot) =>
        !Closed(vendor, day) && HallReservation.Slots.Contains(slot) &&
        day.ToDateTime(new TimeOnly(slot == "Evening" ? 16 : 6, 0)) > DateTime.UtcNow.AddMinutes(330) &&
        !Requests.Any(r => r.Service == "halls" && r.VendorId == vendor && r.Day == day &&
            r.Status == "Confirmed" && HallReservation.Overlaps(r.Reservation?.Slot ?? "Full day", slot));
}

public sealed partial class DemoStore
{
    private BasketItem? HallItem(IFormCollection form, DateOnly day)
    {
        if (!int.TryParse(form["vendor"], CultureInfo.InvariantCulture, out var id) ||
            !int.TryParse(form["guests"], CultureInfo.InvariantCulture, out var guests)) return null;
        var vendor = data.Vendors.FirstOrDefault(v => v.Id == id && v.Service == "Wedding halls" && v.Listed && IsExternal(v));
        var slot = form["slot"].ToString();
        var notes = form["details"].ToString().Trim();
        if (vendor == null || notes.Length > 160 || !HallReservation.Slots.Contains(slot)) return null;
        var hall = Hall.For(vendor);
        if (guests < 1 || guests > hall.Capacity) return null;
        var details = $"{slot} · {HallReservation.Hours(slot)} IST · {guests} guests";
        if (notes.Length > 0) details += " · " + notes;
        return new("halls", vendor.Name, day, details, id, Rate: hall.Price(slot), Reservation: new(slot, guests));
    }
}
