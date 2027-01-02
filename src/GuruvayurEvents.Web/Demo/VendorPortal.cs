using System.Globalization;
using System.Security.Claims;
using Microsoft.AspNetCore.Antiforgery;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Identity;

namespace GuruvayurEvents.Web.Demo;

public record VendorLogin(int VendorId, string Username, string PasswordHash, Guid Version);
public record VendorOffer(Guid Version, string Description, Dictionary<string, int> Prices, int Quantity, string RoomType, byte[]? Cover = null)
{
    public static Dictionary<string, string> Fields(string service) => service switch
    {
        "Accommodation" => new() { ["night"] = "Nightly room rate" },
        "Wedding halls" => new() { ["morning"] = "Morning rate", ["evening"] = "Evening rate", ["full"] = "Full day rate" },
        "Bridal makeup" => MakeupAppointment.Packages.Where(p => p.Price > 0).ToDictionary(p => p.Key, p => p.Name),
        "Photography" => CoveragePackage.All.Where(p => p.Price > 0).ToDictionary(p => p.Key, p => p.Name),
        "Catering" => CateringMenu.All.Where(p => p.Rate > 0).ToDictionary(p => p.Key, p => p.Name + " per guest"),
        _ => []
    };
}

public partial record DemoData
{
    public VendorLogin[] VendorLogins { get; init; } = [];
    public bool Closed(int id, DateOnly day) => Vendors.Any(v => v.Id == id && v.ClosedDates.Contains(day));
}

public record VendorDashboard(Vendor Business, BookingRow[] Bookings, Room[] Rooms);

public sealed partial class DemoStore
{
    private static bool ValidLogin(string username, string password) =>
        username.Length is >= 3 and <= 40 && username.All(c => char.IsAsciiLetterOrDigit(c) || c is '.' or '-' or '_')
        && password.Length is >= 12 and <= 256 && !string.IsNullOrWhiteSpace(password);

    private VendorLogin NewLogin(int id, string username, string password) =>
        new(id, username, hasher.HashPassword(username, password), Guid.NewGuid());

    public string RegisterVendor(IFormCollection form)
    {
        lock (gate)
        {
            string Field(string key) => form[key].ToString().Trim();
            var username = Field("username").ToLowerInvariant();
            var password = form["password"].ToString();
            if (!ValidLogin(username, password) || Field("email").Length == 0) return "invalid";
            if (data.VendorLogins.Any(l => l.Username == username)) return "duplicate";
            return ManageVendor("vendor", 0, Field, NewLogin(data.Vendors.Length + 1, username, password));
        }
    }

    public ClaimsPrincipal? VendorSignIn(string username, string password)
    {
        lock (gate)
        {
            var login = data.VendorLogins.FirstOrDefault(l => l.Username.Equals(username.Trim(), StringComparison.OrdinalIgnoreCase));
            if (login == null || password.Length is 0 or > 256 ||
                !data.Vendors.Any(v => v.Id == login.VendorId && !v.Paused && IsExternal(v)) ||
                hasher.VerifyHashedPassword(login.Username, login.PasswordHash, password) == PasswordVerificationResult.Failed)
                return null;
            return new ClaimsPrincipal(new ClaimsIdentity(
                [new Claim(ClaimTypes.NameIdentifier, login.Version.ToString()),
                 new Claim(ClaimTypes.Name, login.Username)], "Vendor"));
        }
    }

    private Vendor? Business(ClaimsPrincipal user)
    {
        if (user.Identity?.AuthenticationType != "Vendor" ||
            !Guid.TryParse(user.FindFirstValue(ClaimTypes.NameIdentifier), out var version)) return null;
        var login = data.VendorLogins.FirstOrDefault(l => l.Version == version);
        return data.Vendors.FirstOrDefault(v => v.Id == login?.VendorId && !v.Paused && IsExternal(v));
    }

    public bool ActiveVendor(ClaimsPrincipal user)
    {
        lock (gate) return Business(user) != null;
    }

    public VendorDashboard? Dashboard(ClaimsPrincipal user)
    {
        lock (gate)
        {
            if (Business(user) is not { } vendor) return null;
            var bookings = vendor.Approved ? data.Bookings().Where(r => r.VendorId == vendor.Id &&
                r.Service.VendorCategory == vendor.Service).Select(r => r with { Group = null }).OrderBy(r => r.Day).ToArray() : [];
            return new(vendor, bookings, data.Rooms.Where(r => r.VendorId == vendor.Id).ToArray());
        }
    }

    private void SaveBusiness(Vendor vendor, string action, string reason, Room[]? rooms = null, VendorLogin[]? logins = null)
    {
        var change = new VendorChange(DateTimeOffset.UtcNow, action, reason);
        vendor = vendor with { History = [.. vendor.History, change] };
        Save(data with { Vendors = data.Vendors.Select(v => v.Id == vendor.Id ? vendor : v).ToArray(),
            Rooms = rooms ?? data.Rooms, VendorLogins = logins ?? data.VendorLogins });
    }

    // Staff review exactly the version they saw. A replacement draft never changes the live price.
    private string ReviewOffer(string action, int id, Func<string, string> field)
    {
        var vendor = data.Vendors.FirstOrDefault(v => v.Id == id && IsExternal(v));
        if (vendor == null) return "invalid";
        if (action == "vendor-login")
        {
            var username = field("username").ToLowerInvariant();
            var password = field("password");
            if (!ValidLogin(username, password)) return "invalid";
            if (data.VendorLogins.Any(l => l.VendorId != id && l.Username == username)) return "duplicate";
            SaveBusiness(vendor, "Portal login issued", username, logins:
                [.. data.VendorLogins.Where(l => l.VendorId != id), NewLogin(id, username, password)]);
            return "saved";
        }
        if (vendor.Draft is not { } draft || field("version") != draft.Version.ToString()) return "invalid";
        if (action == "listing-return")
        {
            var note = field("reason");
            if (note.Length is 0 or > 200) return "invalid";
            SaveBusiness(vendor with { Feedback = note }, "Listing returned", note);
            return "saved";
        }
        if (!vendor.Approved || vendor.Feedback.Length != 0) return "invalid";
        var rooms = data.Rooms;
        if (vendor.Service == "Accommodation")
        {
            var existing = rooms.FirstOrDefault(r => r.Id == vendor.PortalRoom && r.VendorId == id);
            if (existing != null && data.Stays.Any(s => s.RoomId == existing.Id && s.Status != "Cancelled" &&
                s.Departure > DemoData.Today) && (existing.Type != draft.RoomType || existing.Quantity > draft.Quantity))
                return "inventory";
            if (rooms.Any(r => r.Id != existing?.Id && r.Type == draft.RoomType &&
                r.Property.Equals(vendor.Name, StringComparison.OrdinalIgnoreCase))) return "duplicate";
            var room = new Room(existing?.Id ?? rooms.Length + 1, id, vendor.Name, draft.RoomType, draft.Quantity, draft.Prices["night"]);
            rooms = existing == null ? [.. rooms, room] : rooms.Select(r => r.Id == existing.Id ? room : r).ToArray();
            vendor = vendor with { PortalRoom = room.Id };
        }
        SaveBusiness(vendor with { Published = draft, Draft = null }, "Listing approved", "", rooms);
        return "saved";
    }

    public string VendorAction(ClaimsPrincipal user, string operation, IFormCollection form, byte[]? cover)
    {
        lock (gate)
        {
            if (Business(user) is not { } vendor) return "forbidden";
            string Field(string key) => form[key].ToString().Trim();
            int Number(string key) => int.TryParse(Field(key), NumberStyles.None, CultureInfo.InvariantCulture, out var n) ? n : 0;
            var id = vendor.Id;
            if (operation == "profile")
            {
                if (Field("email").Length == 0) return "invalid";
                return ManageVendor("profile", id, key => key == "name" ? vendor.Name : Field(key));
            }
            if (operation == "listing")
            {
                var fields = VendorOffer.Fields(vendor.Service);
                var prices = fields.Keys.ToDictionary(k => k, k => Number("price-" + k));
                var limit = vendor.Service == "Catering" ? 20000 : 1000000;
                if (Field("description").Length is 0 or > 300 || prices.Values.Any(p => p < 1 || p > limit)) return "invalid";
                if (vendor.Service == "Accommodation" &&
                    (Field("type").Length is 0 or > 60 || Number("quantity") is < 1 or > 1000)) return "invalid";
                var draft = new VendorOffer(Guid.NewGuid(), Field("description"), prices,
                    vendor.Service == "Accommodation" ? Number("quantity") : 0,
                    vendor.Service == "Accommodation" ? Field("type") : "",
                    cover ?? (Field("removeCover") == "yes" ? null : (vendor.Draft ?? vendor.Published)?.Cover));
                SaveBusiness(vendor with { Draft = draft, Feedback = "" }, "Listing submitted", "");
                return "saved";
            }
            if (!vendor.Listed) return "forbidden";
            if (operation is "close" or "open")
            {
                if (!DateOnly.TryParseExact(Field("day"), "yyyy-MM-dd", CultureInfo.InvariantCulture,
                    DateTimeStyles.None, out var date) || date < DemoData.Today) return "invalid";
                if (operation == "close" && (data.Requests.Any(r => r.VendorId == id && r.Day == date && r.Status == "Confirmed") ||
                    data.Stays.Any(s => s.Status == "Confirmed" && s.Arrival <= date && s.Departure > date &&
                        data.Rooms.Any(r => r.Id == s.RoomId && r.VendorId == id)))) return "occupied";
                var dates = vendor.ClosedDates.ToHashSet();
                if (operation == "close") dates.Add(date); else dates.Remove(date);
                SaveBusiness(vendor with { ClosedDates = dates.Order().ToArray() }, "Availability · " + operation, Field("day"));
                return "saved";
            }
            if (operation is not ("accept" or "decline")) return "forbidden";
            var row = data.Bookings().FirstOrDefault(r => r.VendorId == id && r.Service.VendorCategory == vendor.Service &&
                r.Reference == Field("reference"));
            if (row == null) return "forbidden";
            if (row.Status != "Pending" || row.Paid || row.ReviewPending || row.Quote == "Offered") return "invalid";
            if (operation == "accept" && row.Day < DemoData.Today) return "unavailable";
            var action = operation == "decline" ? "cancel" : row.Quote == "Needed" ? "quote" : "confirm";
            var values = new FormCollection(new()
            {
                ["id"] = row.Id.ToString(CultureInfo.InvariantCulture),
                ["vendor"] = id.ToString(CultureInfo.InvariantCulture), ["rate"] = Field("rate")
            });
            return Apply(row.IsStay ? action : "service-" + action, values, vendor);
        }
    }
}

public static class VendorRoutes
{
    public static void UseVendorPortal(this WebApplication app)
    {
        app.Use(async (context, next) =>
        {
            if (context.Request.Path.StartsWithSegments("/vendor"))
            {
                var ticket = await context.AuthenticateAsync("Vendor");
                context.User = ticket.Principal ?? new ClaimsPrincipal(new ClaimsIdentity());
                if (ticket.Succeeded && !context.RequestServices.GetRequiredService<DemoStore>().ActiveVendor(context.User))
                {
                    await context.SignOutAsync("Vendor");
                    context.User = new ClaimsPrincipal(new ClaimsIdentity());
                }
            }
            await next(context);
        });
        app.MapPost("/vendor/{operation}", async (string operation, HttpContext context, DemoStore store, IAntiforgery csrf) =>
        {
            if (!await csrf.IsRequestValidAsync(context)) return Results.BadRequest();
            var form = await context.Request.ReadFormAsync();
            if (operation == "logout")
            {
                await context.SignOutAsync("Vendor");
                return Results.LocalRedirect("/vendor");
            }
            if (operation is "register" or "login")
            {
                if (context.User.Identity?.IsAuthenticated == true) return Results.StatusCode(403);
                if (operation == "register")
                {
                    var registered = store.RegisterVendor(form);
                    if (registered != "saved") return Results.LocalRedirect("/vendor?result=" + registered);
                }
                var user = store.VendorSignIn(form["username"].ToString(), form["password"].ToString());
                if (user == null) return Results.LocalRedirect("/vendor?result=login");
                await context.SignInAsync("Vendor", user);
                return Results.LocalRedirect("/vendor");
            }
            byte[]? cover = null;
            if (operation == "listing" && form.Files.GetFile("cover") is { Length: > 0 } upload)
            {
                if (upload.Length > 512 * 1024) return Results.LocalRedirect("/vendor?result=cover");
                using var buffer = new MemoryStream();
                await upload.CopyToAsync(buffer, context.RequestAborted);
                cover = buffer.ToArray();
                if (cover is not [0xff, 0xd8, 0xff, .., 0xff, 0xd9])
                    return Results.LocalRedirect("/vendor?result=cover");
            }
            var result = store.VendorAction(context.User, operation, form, cover);
            if (result == "forbidden") return Results.StatusCode(403);
            return Results.LocalRedirect("/vendor?result=" + result);
        }).RequireRateLimiting("vendor-actions");
    }
}
