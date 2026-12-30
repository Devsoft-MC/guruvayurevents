using System.Globalization;
using Microsoft.AspNetCore.Antiforgery;
using Microsoft.Extensions.Caching.Memory;

namespace GuruvayurEvents.Web.Demo;

public record BasketItem(string Key, string Title, DateOnly Day, string Details, int? VendorId,
    int RoomId = 0, DateOnly Departure = default, int Rate = 0, int Adults = 0, int Children = 0, FlowerOrder? Flowers = null, Trip? Trip = null)
{
    public long Amount => (long)Rate * (Key == "stays" ? Departure.DayNumber - Day.DayNumber : Flowers?.Quantity ?? 1);
    public string Service => DemoService.All.Single(s => s.Key == Key).Title;
}

public record DemoBasket(Guid Revision, BasketItem[] Items, string? Receipt = null)
{
    public static DemoBasket Empty() => new(Guid.NewGuid(), []);
}

// The cookie is an opaque browser identifier. Draft items and receipts stay server-side.
public sealed class BasketSession
{
    public DemoBasket Current { get; internal set; } = DemoBasket.Empty();
}

public static class BasketRoutes
{
    public static void UseBaskets(this WebApplication app)
    {
        const string cookie = "Guruvayur.Basket";
        app.Use(async (context, next) =>
        {
            var path = context.Request.Path;
            if (path == "/" || path.StartsWithSegments("/services") || path.StartsWithSegments("/booking"))
            {
                var cache = context.RequestServices.GetRequiredService<IMemoryCache>();
                var id = context.Request.Cookies[cookie];
                if (!Guid.TryParseExact(id, "N", out var key) || !cache.TryGetValue(key, out BasketSession? session) || session == null)
                {
                    key = Guid.NewGuid();
                    session = cache.Set(key, new BasketSession(), new MemoryCacheEntryOptions
                    {
                        SlidingExpiration = TimeSpan.FromHours(2)
                    });
                    context.Response.Cookies.Append(cookie, key.ToString("N"), new CookieOptions
                    {
                        HttpOnly = true, SameSite = SameSiteMode.Lax, Secure = context.Request.IsHttps, Path = "/"
                    });
                }
                context.Items[typeof(BasketSession)] = session;
            }
            await next(context);
        });

        app.MapPost("/booking/{operation}", async (string operation, HttpContext context,
            IAntiforgery antiforgery, DemoStore store) =>
        {
            if (!await antiforgery.IsRequestValidAsync(context)) return Results.BadRequest();
            var form = await context.Request.ReadFormAsync();
            var session = (BasketSession)context.Items[typeof(BasketSession)]!;
            var result = store.UpdateBasket(session, operation, form);
            return Results.LocalRedirect("/booking?result=" + result +
                (operation == "now" && result == "added" ? "#checkout" : ""));
        });
    }

    public static DemoBasket? Basket(this HttpContext context) =>
        (context.Items[typeof(BasketSession)] as BasketSession)?.Current;
}

public sealed partial class DemoStore
{
    public string UpdateBasket(BasketSession session, string operation, IFormCollection form)
    {
        int Number(string key) => int.TryParse(form[key], NumberStyles.None, CultureInfo.InvariantCulture, out var n) ? n : -1;
        DateOnly Date(string key) => DateOnly.TryParseExact(form[key], "yyyy-MM-dd",
            CultureInfo.InvariantCulture, DateTimeStyles.None, out var d) ? d : default;

        lock (gate)
        {
            var basket = session.Current;
            if (!Guid.TryParse(form["revision"], out var revision) || revision != basket.Revision) return "stale";
            if (operation == "submit") return SubmitBasket(session, form["name"].ToString().Trim());
            if (operation == "remove")
            {
                var index = Number("index");
                if (index < 0 || index >= basket.Items.Length) return "invalid";
                session.Current = new(Guid.NewGuid(), basket.Items.Where((_, i) => i != index).ToArray());
                return "removed";
            }
            if (operation is not ("add" or "now")) return "invalid";
            var service = DemoService.All.FirstOrDefault(s => s.Key == form["service"].ToString());
            if (service == null) return "invalid";
            var day = Date("day");
            if (day < DemoData.Today) return "dates";
            BasketItem item;
            if (service.Key == "stays")
            {
                var room = data.Rooms.FirstOrDefault(r => r.Id == Number("id"));
                var adults = Number("adults");
                var children = Number("children");
                var end = Date("departure");
                if (room == null || end.DayNumber - day.DayNumber is < 1 or > 365) return "dates";
                if (adults is < 1 or > 6 || children is < 0 or > 5 || adults + children > room.Capacity) return "capacity";
                item = new("stays", room.Property, day, room.Type, room.VendorId, room.Id, end, room.Rate, adults, children);
            }
            else if (service.Key == "tours")
            {
                var tour = Tour.All.FirstOrDefault(t => t.Slug == form["package"].ToString());
                if (tour == null || Trip.Parse(form, tour, day) is not { } trip) return "trip";
                item = new("tours", tour.Title, day, trip.Summary(), null, Rate: tour.Fare, Trip: trip);
            }
            else if (service.Key == "flowers")
            {
                var product = FlowerProduct.All.FirstOrDefault(p => p.Slug == form["product"].ToString());
                if (product == null || FlowerOrder.Parse(form, product, day) is not { } order) return "flowers";
                item = new(service.Key, product.Title, day, order.Summary(), null, Rate: product.Price, Flowers: order);
            }
            else
            {
                var listing = FindListing(service, form["listing"].ToString(), day);
                var details = form["details"].ToString().Trim();
                if (listing == null || details.Length is 0 or > 220) return "invalid";
                item = new(service.Key, listing.Title, day, details, listing.VendorId);
            }
            if (basket.Items.Contains(item)) return "duplicate";
            BasketItem[] items = [.. basket.Items, item];
            var issue = ValidateBasket(items);
            if (issue != null) return issue;
            session.Current = new(Guid.NewGuid(), items);
            return "added";
        }
    }

    private Listing? FindListing(DemoService service, string title, DateOnly day) =>
        DemoCatalogue.Browse(service, data, data.Vendors.Where(IsExternal).ToArray(), day, day, null, false)
            .FirstOrDefault(x => x.Title == title);

    private string? ValidateBasket(BasketItem[] items)
    {
        var demand = new Dictionary<(int, DateOnly), int>();
        foreach (var item in items)
        {
            if (item.Trip != null && !item.Trip.Future()) return "trip";
            if (item.Flowers != null && !item.Flowers.IsFuture(item.Day)) return "flowers";
            if (item.Day < DemoData.Today) return "dates";
            var service = DemoService.All.Single(s => s.Key == item.Key);
            if (item.Key != "stays")
            {
                var listing = FindListing(service, item.Title, item.Day);
                if (listing == null || listing.VendorId != item.VendorId) return "unavailable";
                continue;
            }
            var room = data.Rooms.FirstOrDefault(r => r.Id == item.RoomId);
            if (room == null || room.Property != item.Title || room.Type != item.Details || room.VendorId != item.VendorId
                || !data.Vendors.Any(v => v.Id == room.VendorId && v.Service == "Accommodation" && v.Approved && IsExternal(v)))
                return "unavailable";
            if (room.Rate != item.Rate) return "rate";
            for (var date = item.Day; date < item.Departure; date = date.AddDays(1))
            {
                var key = (room.Id, date);
                demand[key] = demand.GetValueOrDefault(key) + 1;
                if (demand[key] > data.Available(room, date)) return "sold-out";
            }
        }
        return null;
    }

    // Caller holds the same lock as room confirmations and vendor changes.
    private string SubmitBasket(BasketSession session, string name)
    {
        var items = session.Current.Items;
        if (name.Length is 0 or > 80 || items.Length == 0) return "invalid";
        var issue = ValidateBasket(items);
        if (issue != null) return issue;
        var reference = "GE-" + Guid.NewGuid().ToString("N")[..12].ToUpperInvariant();
        var stays = data.Stays.ToList();
        var requests = data.Requests.ToList();
        foreach (var item in items)
        {
            if (item.Key == "stays")
                stays.Add(new(1001 + stays.Count, item.RoomId, name, item.Day, item.Departure, item.Rate,
                    "Pending", Group: reference, Adults: item.Adults, Children: item.Children));
            else
                requests.Add(new(requests.Count + 1, item.Key, name, item.Day,
                    item.VendorId == null ? $"{item.Title} · {item.Details}" : item.Details,
                    checked((int)item.Amount), VendorId: item.VendorId, Group: reference, Flowers: item.Flowers, Trip: item.Trip));
        }
        Save(data with { Stays = stays.ToArray(), Requests = requests.ToArray() });
        session.Current = new(Guid.NewGuid(), [], reference);
        return "submitted";
    }
}
