using System.Globalization;

namespace GuruvayurEvents.Web.Demo;

public record CateringMenu(string Key, string Name, string Dishes, int Rate, int Photo, string[] Meals)
{
    public static readonly CateringMenu[] All =
    [
        new("breakfast", "Kerala breakfast", "Idli, dosa, vada, sambar, coconut chutney and tea", 150, 3, ["Breakfast"]),
        new("sadya", "Wedding sadya", "Rice, parippu, avial, thoran, sambar, pappadam and two payasams", 320, 1, ["Lunch"]),
        new("buffet", "Celebration buffet", "Appam, vegetable stew, pulao, paneer curry, salad and dessert", 450, 2, ["Lunch", "Dinner"]),
        new("custom", "Custom menu", "Tell us which dishes and service arrangements you need", 0, 2, ["Breakfast", "Lunch", "Dinner"])
    ];
}

public record CateringOrder(string Menu, string Meal, int Guests, string Venue, string Diet, string Notes,
    string Stage = "Scheduled")
{
    public static readonly string[] Preferences = ["Standard menu", "Vegetarian", "Vegan", "No onion or garlic", "Other"];
    public static int Capacity(int id) => (id % 3) switch { 0 => 300, 1 => 150, _ => 500 };
    public static TimeOnly StartOf(string meal) => meal switch
    {
        "Breakfast" => new(7, 0),
        "Lunch" => new(11, 0),
        "Dinner" => new(18, 0),
        _ => throw new ArgumentException("Unknown meal", nameof(meal))
    };
    public static string Window(string meal) => $"{StartOf(meal):HH:mm}–{StartOf(meal).AddHours(3):HH:mm}";
    public string? Next() => Stage switch
    {
        "Scheduled" => "Preparing",
        "Preparing" => "Serving",
        "Serving" => "Completed",
        _ => null
    };
}

public partial record DemoData
{
    public int CateringRemaining(int vendor, DateOnly day, string meal)
    {
        if (Closed(vendor, day) || day.ToDateTime(CateringOrder.StartOf(meal)) <= DateTime.UtcNow.AddMinutes(330)) return 0;
        var remaining = CateringOrder.Capacity(vendor);
        foreach (var request in Requests)
        {
            if (request.Service != "catering" || request.VendorId != vendor || request.Day != day ||
                request.Status != "Confirmed") continue;
            // Older free-text requests have no reliable meal period or guest count.
            if (request.Catering == null) return 0;
            if (request.Catering.Meal == meal) remaining -= request.Catering.Guests;
        }
        return Math.Max(0, remaining);
    }

    public bool CanCater(int vendor, DateOnly day, CateringOrder? order) =>
        order != null ? CateringRemaining(vendor, day, order.Meal) >= order.Guests :
        day >= Today && !Requests.Any(r => r.Service == "catering" && r.VendorId == vendor &&
            r.Day == day && r.Status == "Confirmed");
}

public sealed partial class DemoStore
{
    private BasketItem? CateringItem(IFormCollection form, DateOnly day)
    {
        if (!int.TryParse(form["vendor"], CultureInfo.InvariantCulture, out var id) ||
            !int.TryParse(form["guests"], CultureInfo.InvariantCulture, out var guests) ||
            guests < 1 || guests > CateringOrder.Capacity(id)) return null;
        var vendor = data.Vendors.FirstOrDefault(v => v.Id == id && v.Service == "Catering" && v.Listed && IsExternal(v));
        var menu = CateringMenu.All.FirstOrDefault(m => m.Key == form["menu"].ToString());
        var meal = form["meal"].ToString();
        var diet = form["diet"].ToString();
        var venue = form["venue"].ToString().Trim();
        var notes = form["details"].ToString().Trim();
        if (vendor == null || menu == null || !menu.Meals.Contains(meal) || !CateringOrder.Preferences.Contains(diet) ||
            venue.Length is 0 or > 100 || notes.Length > 240 || (menu.Rate == 0 || diet == "Other") && notes.Length == 0)
            return null;
        menu = menu with { Rate = vendor.Price(menu.Key, menu.Rate) };
        var order = new CateringOrder(menu.Key, meal, guests, venue, diet, notes);
        var details = $"{meal} · {CateringOrder.Window(meal)} IST · {menu.Name} · {guests} guests";
        if (menu.Rate > 0) details += $" × ₹{menu.Rate}";
        details += $" · {venue} · {diet}";
        if (notes.Length > 0) details += " · " + notes;
        return new("catering", vendor.Name, day, details, id, Rate: menu.Rate * guests, Catering: order);
    }
}
