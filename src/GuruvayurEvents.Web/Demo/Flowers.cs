using System.Globalization;

namespace GuruvayurEvents.Web.Demo;

public record FlowerCategory(string Key, string Name, int Cover, string Description)
{
    public static readonly FlowerCategory[] All =
    [
        new("weddings", "Wedding Decorations", 8, "Stages, mandapams, entrances and wedding halls"),
        new("festivals", "Temple & Festival Decorations", 12, "Temple gates, processions and festival pandals"),
        new("traditional", "Religious & Traditional Decorations", 14, "Poojas, housewarmings, Vishu and Onam"),
        new("parties", "Event & Party Decorations", 16, "Engagements, birthdays and anniversaries"),
        new("corporate", "Corporate Decorations", 19, "Office openings, conferences and hotel displays"),
        new("garlands", "Garlands & Floral Accessories", 1, "Wedding pairs, temple strings and bridal flowers"),
        new("bouquets", "Bouquets & Gifts", 21, "Hand-tied bouquets, baskets and arrangements"),
        new("bulk", "Bulk & Custom Orders", 22, "Loose flowers, wholesale supply and recurring orders")
    ];
}

// Illustrative local prices in rupees. A zero price requires a staff quotation.
public record FlowerProduct(string Slug, string Title, string Category, string Description,
    int Photo, string Unit, string[] Options, int Price = 0, bool OnSite = false)
{
    public string Image => $"/demo/flowers-{Photo}.jpg";
    public FlowerCategory Group => FlowerCategory.All.Single(c => c.Key == Category);
    public string Action => Price > 0 ? "Book Now" : "Request Quotation";

    private static FlowerProduct Decor(string category, string slug, string title, int photo, string description) =>
        new(slug, title, category, description, photo, "setup",
            ["Traditional Kerala", "Contemporary", "Minimal", "Custom design"], OnSite: true);

    public static IReadOnlyList<FlowerProduct> All { get; } =
    [
        Decor("weddings", "wedding-stage", "Wedding Stage Decoration", 8, "A floral backdrop framing the couple’s seating and photo area."),
        Decor("weddings", "mandapam", "Wedding Mandapam Decoration", 9, "Jasmine curtains, decorated pillars and a canopy for the ceremony."),
        Decor("weddings", "wedding-hall", "Wedding Hall Decoration", 11, "Coordinated aisle, seating and dining area flowers."),
        Decor("weddings", "wedding-entrance", "Wedding Entrance Decoration", 10, "A welcome arch sized to the venue entrance."),
        Decor("weddings", "reception", "Reception stage", 8, "Layered flower panels with space for portraits and group photos."),
        Decor("weddings", "home-wedding", "Home wedding", 9, "A compact ceremony setting for a veranda or courtyard."),
        Decor("weddings", "aisle", "Wedding aisle", 23, "Flower stands and chair posies along the bridal walkway."),

        Decor("festivals", "temple-gate", "Temple gateway", 12, "Garlands and leafy borders fitted around the temple entrance."),
        Decor("festivals", "pandal", "Festival pandal", 13, "A ceiling of alternating marigold strings and foliage."),
        Decor("festivals", "procession", "Procession decorations", 3, "Floral swags and borders for a procession vehicle."),
        Decor("festivals", "festival-arch", "Festival floral arch", 12, "A freestanding welcome gate for festival visitors."),
        Decor("festivals", "lamp", "Festival lamp display", 15, "Flower rings arranged around ceremonial lamps."),
        Decor("festivals", "festival-stage", "Festival stage", 13, "Garland backdrops for music and cultural performances."),
        Decor("festivals", "temple-court", "Temple courtyard", 14, "Petal patterns and floral borders around the gathering area."),

        Decor("traditional", "pooja", "Pooja decorations", 15, "A small altar with loose petals, garlands and lamp flowers."),
        Decor("traditional", "housewarming", "Housewarming", 12, "A flower toran and ceremonial arrangements for your new home."),
        Decor("traditional", "vishu", "Vishu kani", 15, "Seasonal yellow flowers and a traditional kani setting."),
        Decor("traditional", "onam", "Onam pookalam", 14, "A layered floral carpet designed for your entrance or hall."),
        Decor("traditional", "naming", "Naming ceremony", 10, "Delicate flowers around the cradle and family seating."),
        Decor("traditional", "first-rice", "Choroonu ceremony", 15, "A traditional setting for the first rice feeding."),
        Decor("traditional", "betrothal", "Nischayam ceremony", 9, "A ceremonial platform and flowers for the exchange of trays."),

        Decor("parties", "engagement", "Engagement backdrop", 17, "A floral ring for the couple and the ring exchange."),
        Decor("parties", "birthday", "Birthday party", 16, "Flowers and balloons around a themed cake table."),
        Decor("parties", "anniversary", "Anniversary dinner", 7, "Low table arrangements in your chosen anniversary colours."),
        Decor("parties", "shower", "Baby shower", 16, "A soft floral backdrop with space for family photos."),
        Decor("parties", "reunion", "Family reunion", 11, "Coordinated welcome flowers and banquet table displays."),
        Decor("parties", "photo-corner", "Photo corner", 17, "A freestanding floral frame for guest portraits."),
        Decor("parties", "garden", "Garden party", 10, "Outdoor arches and flower clusters for a garden gathering."),

        Decor("corporate", "office", "Office inauguration", 15, "Ceremonial lamp, ribbon area and entrance flowers."),
        Decor("corporate", "exhibition", "Exhibition stand", 23, "Flower stands and counter arrangements in brand colours."),
        Decor("corporate", "conference", "Conference stage", 19, "Podium sprays and panel table flowers below microphone level."),
        Decor("corporate", "hotel", "Hotel lobby", 18, "A large statement vase and matching reception desk flowers."),
        Decor("corporate", "store", "Shop opening", 10, "A launch arch and floral accents around the storefront."),
        Decor("corporate", "awards", "Awards ceremony", 19, "Stage flowers and presentation table arrangements."),
        Decor("corporate", "boardroom", "Boardroom flowers", 7, "Low arrangements that keep sight lines clear across the table."),

        new("jasmine", "Jasmine garlands", "garlands", "Fragrant white buds strung for a wedding ceremony.", 1, "pair", ["Classic white", "Rose accents", "Extra long"]),
        new("rose", "Rose garlands", "garlands", "Layered rose petals for a bridal exchange.", 2, "pair", ["Deep pink", "Red and white", "Blush pink"]),
        new("marigold", "Marigold garlands", "garlands", "One metre of fresh flowers for an entrance.", 3, "string", ["Yellow", "Orange", "Orange and yellow"], 120),
        new("temple", "Temple garland", "garlands", "A single garland for a temple offering.", 1, "garland", ["Jasmine", "Rose", "Mixed flowers"]),
        new("bridal", "Bridal hair flowers", "garlands", "A jasmine wrap shaped for a bridal bun.", 20, "wrap", ["Single layer", "Double layer"]),
        new("bracelet", "Floral wristlet", "garlands", "A short band of fresh buds with a ribbon tie.", 6, "wristlet", ["White ribbon", "Gold ribbon"], 180),
        new("pin", "Rose buttonhole", "garlands", "A single rose with a leaf and pin for a jacket.", 4, "pin", ["Pink", "Red"], 150),

        new("pink-roses", "Pink rose bouquet", "bouquets", "Hand-tied pink roses with greenery and a satin bow.", 4, "bouquet", ["6 stems", "12 stems", "24 stems"]),
        new("lilies", "Lily & carnation bouquet", "bouquets", "White lilies and peach carnations in a paper wrap.", 5, "bouquet", ["Petite", "Classic", "Large"]),
        new("centre-piece", "Celebration centrepiece", "bouquets", "A low display of mixed flowers for a reception table.", 7, "arrangement", ["Soft pastels", "Bright colours", "White and green"]),
        new("gift-basket", "Rose gift basket", "bouquets", "A wicker basket with twelve roses and a handwritten card.", 21, "basket", ["Blush", "Mixed pink"], 1450),
        new("birthday-roses", "Birthday roses", "bouquets", "Six pink roses with a birthday message.", 4, "bouquet", ["Kraft wrap", "White wrap"], 650),
        new("orchids", "Orchid vase", "bouquets", "A tall vase arrangement for a special occasion.", 18, "vase", ["Purple orchids", "White orchids"]),
        new("thank-you", "Thank-you bouquet", "bouquets", "A small mixed bouquet of six seasonal stems.", 5, "bouquet", ["Warm tones", "Pastels"], 550),

        new("buds", "Loose jasmine buds", "bulk", "Fresh buds for an offering or a floral hair arrangement.", 6, "pack", ["100 g", "250 g", "500 g"]),
        new("loose-marigold", "Loose marigolds", "bulk", "One kilogram of marigolds for floral carpets.", 22, "bag", ["Orange", "Yellow"], 280),
        new("petals", "Rose petals", "bulk", "A 250 g pack for a ceremony or petal shower.", 22, "pack", ["Pink", "Red"], 250),
        new("pookalam-kit", "Pookalam flower kit", "bulk", "Colour-sorted loose flowers for a DIY floral carpet.", 14, "kit", ["Three colours", "Five colours", "Seven colours"]),
        new("wholesale", "Wholesale flower supply", "bulk", "Mixed seasonal flowers for florists and event teams.", 22, "lot", ["By weight", "By stem", "Mixed order"]),
        new("weekly", "Recurring flower supply", "bulk", "Specify the start date, frequency and duration for a supply quote.", 18, "order", ["Daily", "Weekly", "Monthly"]),
        Decor("bulk", "bespoke", "Custom floral installation", 23, "Describe the dimensions, theme and colours for a made-to-order design.")
    ];
}

public record FlowerOrder(string Product, string Option, int Quantity, string Unit, string Method,
    TimeOnly Time, string Destination, string Notes, string Stage = "Scheduled", int? Budget = null)
{
    public string Summary() =>
        $"{Quantity} × {Unit} · {Option} · {Method} at {Time:HH:mm} IST · {Destination}"
        + (Budget is int amount ? $" · Budget INR {amount}" : "")
        + (Notes.Length == 0 ? "" : $" · {Notes}");

    public string? NextStage() => Stage switch
    {
        "Scheduled" => "Preparing",
        "Preparing" when Method == "Setup" => "Setting up",
        "Setting up" => "Completed",
        "Preparing" => Method == "Delivery" ? "Out for delivery" : "Ready for pickup",
        "Out for delivery" => "Delivered",
        "Ready for pickup" => "Collected",
        _ => null
    };

    public bool IsFuture(DateOnly day) => day.ToDateTime(Time) > DateTime.UtcNow.AddMinutes(330);

    public static FlowerOrder? Parse(IFormCollection form, FlowerProduct product, DateOnly day)
    {
        string Field(string name) => form[name].ToString().Trim();
        var method = Field("method");
        var option = Field("option");
        var location = method == "Pickup" ? "West Nada, Guruvayur" : Field("destination");
        int? budget = null;
        if (Field("budget").Length > 0)
        {
            if (product.Price > 0 || !int.TryParse(Field("budget"), NumberStyles.None,
                CultureInfo.InvariantCulture, out var amount) || amount is < 1 or > 10000000) return null;
            budget = amount;
        }
        if (!int.TryParse(Field("quantity"), NumberStyles.None, CultureInfo.InvariantCulture, out var quantity)
            || quantity is < 1 or > 100 || !product.Options.Contains(option)
            || (product.OnSite ? method != "Setup" : method is not ("Pickup" or "Delivery")) || location.Length is 0 or > 160
            || Field("details").Length > 200
            || !TimeOnly.TryParseExact(Field("time"), "HH:mm", CultureInfo.InvariantCulture, DateTimeStyles.None, out var time))
            return null;
        var order = new FlowerOrder(product.Slug, option, quantity, product.Unit, method, time, location, Field("details"), Budget: budget);
        return order.IsFuture(day) ? order : null;
    }
}
