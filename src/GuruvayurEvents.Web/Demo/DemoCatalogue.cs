namespace GuruvayurEvents.Web.Demo;

public record RoomOption(Room Room, int Available);
public record Listing(string Title, string Description, int? VendorId, int? Price, int Photo, RoomOption[] Options);

public static class DemoCatalogue
{
    public static IEnumerable<Listing> Browse(DemoService service, DemoData data, Vendor[] vendors,
        DateOnly arrival, DateOnly departure, string? roomType, bool includeQuotes = true)
    {
        var providers = vendors.Where(v => v.Service == service.VendorCategory).OrderBy(v => v.Id).ToArray();
        if (service.Key == "stays")
        {
            var properties = data.Rooms
                .GroupBy(r => (r.VendorId, r.Property));
            var index = 0;
            foreach (var property in properties)
            {
                index++;
                if (!providers.Any(v => v.Id == property.Key.VendorId && v.Approved)) continue;
                var options = property.Where(r => string.IsNullOrEmpty(roomType) || r.Type == roomType)
                    .Select(r => new RoomOption(r, data.Remaining(r, arrival, departure)))
                    .Where(o => o.Available > 0).OrderBy(o => o.Room.Rate).ToArray();
                if (options.Length == 0) continue;
                yield return new(property.Key.Property, string.Join(" · ", options.Select(o => o.Room.Type)),
                    property.Key.VendorId, options[0].Room.Rate, index, options);
            }
            yield break;
        }

        var quotes = includeQuotes
            ? data.Requests.Where(r => r.Service == service.Key && r.Status != "Cancelled" && r.Total > 0)
            : Enumerable.Empty<ServiceRequest>();
        if (service.Key == "flowers")
        {
            foreach (var flower in FlowerProduct.All)
                yield return new(flower.Title, flower.Description, null, null, flower.Photo, []);
            yield break;
        }
        if (service.Key == "tours")
        {
            foreach (var tour in Tour.All)
                yield return new(tour.Title, tour.Route, null, tour.Fare == 0 ? null : tour.Fare, tour.Photo ?? tour.Group.Photo, []);
            yield break;
        }

        foreach (var (i, vendor) in providers.Index())
        {
            if (!vendor.Approved) continue;
            var price = quotes.Where(r => r.VendorId == vendor.Id && r.Status == "Confirmed").Min(r => (int?)r.Total);
            yield return new(vendor.Name, service.Details, vendor.Id, price, i + 1, []);
        }
    }
}
