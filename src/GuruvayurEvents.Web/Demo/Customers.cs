using System.Security.Claims;
using System.Security.Cryptography;
using Microsoft.AspNetCore.Antiforgery;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Identity;

namespace GuruvayurEvents.Web.Demo;

public record CustomerLogin(Guid Id, string Username, string PasswordHash);
public record CustomerBooking(Guid Id, string Reference, Guid? Owner, string Email, DateTimeOffset Created);
public record CustomerHistory(CustomerBooking Booking, BookingRow[] Items);
public record Cancellation(string Reason, bool Declined = false);
public partial record DemoData
{
    public CustomerLogin[] Customers { get; init; } = [];
    public CustomerBooking[] CustomerBookings { get; init; } = [];
}

public sealed partial class DemoStore
{
    private sealed record GuestCode(string Value, DateTimeOffset Expires, int Attempts);
    private readonly Dictionary<Guid, GuestCode> codes = [];

    private static ClaimsPrincipal CustomerIdentity(Guid id, string name, string role) =>
        new(new ClaimsIdentity([new Claim(ClaimTypes.NameIdentifier, id.ToString()),
            new Claim(ClaimTypes.Name, name), new Claim(ClaimTypes.Role, role)], "Customer"));

    public ClaimsPrincipal? CustomerLoginFor(string username, string password, bool create)
    {
        lock (gate)
        {
            var name = username.Trim().ToLowerInvariant();
            if (!ValidLogin(name, password)) return null;
            var account = data.Customers.FirstOrDefault(a => a.Username == name);
            if (create)
            {
                if (account != null) return null;
                account = new(Guid.NewGuid(), name, hasher.HashPassword(name, password));
                Save(data with { Customers = [.. data.Customers, account] });
            }
            else if (account == null || hasher.VerifyHashedPassword(name, account.PasswordHash, password)
                == PasswordVerificationResult.Failed) return null;
            return CustomerIdentity(account.Id, account.Username, "Customer");
        }
    }

    private static Guid CustomerId(ClaimsPrincipal user) => user.Identity?.AuthenticationType == "Customer"
        && Guid.TryParse(user.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : Guid.Empty;

    private static bool Owns(ClaimsPrincipal user, CustomerBooking booking) =>
        user.IsInRole("Customer") ? booking.Owner == CustomerId(user) :
        user.IsInRole("Guest") && booking.Owner == null && booking.Id == CustomerId(user);

    public bool ActiveCustomer(ClaimsPrincipal user)
    {
        lock (gate)
            return user.IsInRole("Customer") ? data.Customers.Any(c => c.Id == CustomerId(user))
                : data.CustomerBookings.Any(b => Owns(user, b));
    }

    private GuestCode IssueCode(CustomerBooking booking)
    {
        var now = DateTimeOffset.UtcNow;
        foreach (var id in codes.Where(c => c.Value.Expires <= now).Select(c => c.Key).ToArray()) codes.Remove(id);
        var code = new GuestCode(RandomNumberGenerator.GetInt32(10000000, 100000000).ToString(
            System.Globalization.CultureInfo.InvariantCulture), now.AddMinutes(10), 5);
        codes[booking.Id] = code;
        return code;
    }

    // The original basket alone can display the initial code. Replacements go only to the local outbox.
    public string? ReceiptCode(DemoBasket basket)
    {
        lock (gate)
        {
            var booking = data.CustomerBookings.FirstOrDefault(b => b.Reference == basket.Receipt && b.Owner == null);
            return booking != null && codes.TryGetValue(booking.Id, out var code) &&
                code.Expires > DateTimeOffset.UtcNow && code.Value == basket.InitialCode ? code.Value : null;
        }
    }

    public void ResendCode(string reference, string email)
    {
        lock (gate)
        {
            var booking = data.CustomerBookings.FirstOrDefault(b => b.Reference == reference && b.Owner == null &&
                b.Email.Length > 0 && b.Email.Equals(email, StringComparison.OrdinalIgnoreCase));
            if (booking == null) return;
            var code = IssueCode(booking);
            var inbox = Path.Combine(Path.GetDirectoryName(path)!, "guest-inbox.txt");
            using var stream = new FileStream(inbox, FileMode.Create, FileAccess.Write, FileShare.None);
            if (!OperatingSystem.IsWindows()) File.SetUnixFileMode(inbox, UnixFileMode.UserRead | UnixFileMode.UserWrite);
            using var writer = new StreamWriter(stream);
            writer.WriteLine($"Local demo only · {booking.Email} · {booking.Reference}");
            writer.WriteLine($"One-time code {code.Value} · expires {code.Expires:yyyy-MM-dd HH:mm:ss} UTC");
        }
    }

    public ClaimsPrincipal? VerifyGuest(ClaimsPrincipal user, string reference, string value)
    {
        lock (gate)
        {
            var booking = data.CustomerBookings.FirstOrDefault(b => b.Reference == reference && b.Owner == null);
            if (booking == null || !codes.Remove(booking.Id, out var code) || code.Expires <= DateTimeOffset.UtcNow)
                return null;
            if (code.Value != value)
            {
                if (code.Attempts > 1) codes[booking.Id] = code with { Attempts = code.Attempts - 1 };
                return null;
            }
            if (user.IsInRole("Customer") && ActiveCustomer(user))
            {
                Save(data with { CustomerBookings = data.CustomerBookings.Select(b =>
                    b.Id == booking.Id ? b with { Owner = CustomerId(user), Email = "" } : b).ToArray() });
                return user;
            }
            return CustomerIdentity(booking.Id, "Guest", "Guest");
        }
    }

    public CustomerHistory[] History(ClaimsPrincipal user)
    {
        lock (gate)
        {
            var rows = data.Bookings().Where(r => r.Group != null).ToLookup(r => r.Group);
            BookingRow WithProvider(BookingRow row)
            {
                var provider = row.Service.Operator(Operations) ?? data.Vendors.FirstOrDefault(v => v.Id == row.VendorId)?.Name;
                return row.IsStay || provider == null ? row : row with { Details = $"{provider} · {row.Details}" };
            }
            return data.CustomerBookings.Where(b => Owns(user, b)).OrderByDescending(b => b.Created)
                .Select(b => new CustomerHistory(b, rows[b.Reference].Select(WithProvider).ToArray())).ToArray();
        }
    }

    public string CustomerDecision(ClaimsPrincipal user, string operation, IFormCollection form)
    {
        lock (gate)
        {
            var booking = data.CustomerBookings.FirstOrDefault(b => b.Reference == form["reference"].ToString() && Owns(user, b));
            if (booking == null) return "forbidden";
            var row = data.Bookings().FirstOrDefault(r => r.Group == booking.Reference && r.Reference == form["item"].ToString());
            if (row == null) return "forbidden";
            if (operation == "cancel")
            {
                var reason = form["reason"].ToString().Trim();
                if (!row.CanRequestCancellation || reason.Length is 0 or > 200) return "invalid";
                var review = new Cancellation(reason);
                if (row.IsStay)
                    Save(data with { Stays = data.Stays.Select(s => s.Id == row.Id ? s with { Review = review } : s).ToArray() });
                else
                    Save(data with { Requests = data.Requests.Select(r => r.Id == row.Id ? r with { Review = review } : r).ToArray() });
                return "requested";
            }
            if (operation is not ("accept" or "decline") || row.Quote != "Offered" || row.Status != "Pending"
                || row.ReviewPending || row.IsStay || row.Paid) return "invalid";
            var accepted = operation == "accept";
            Save(data with { Requests = data.Requests.Select(r => r.Id == row.Id
                ? r with { Quote = accepted ? "Accepted" : "Declined", Status = accepted ? "Pending" : "Cancelled" } : r).ToArray() });
            return accepted ? "accepted" : "declined";
        }
    }
}

public static class CustomerRoutes
{
    public static void UseCustomers(this WebApplication app)
    {
        app.Use(async (context, next) =>
        {
            var path = context.Request.Path;
            if (path == "/" || path.StartsWithSegments("/account") || path.StartsWithSegments("/booking")
                || path.StartsWithSegments("/services"))
            {
                var ticket = await context.AuthenticateAsync("Customer");
                if (ticket.Principal is { } user)
                {
                    if (context.RequestServices.GetRequiredService<DemoStore>().ActiveCustomer(user)) context.User = user;
                    else await context.SignOutAsync("Customer");
                }
            }
            await next(context);
        });

        app.MapPost("/account/{operation}", async (string operation, HttpContext context, IAntiforgery csrf, DemoStore store) =>
        {
            if (!await csrf.IsRequestValidAsync(context)) return Results.BadRequest();
            var form = await context.Request.ReadFormAsync();
            var reference = form["reference"].ToString().Trim().ToUpperInvariant();
            if (operation == "logout")
            {
                await context.SignOutAsync("Customer");
                context.Response.Cookies.Delete("Guruvayur.Basket");
                return Results.LocalRedirect("/account");
            }
            if (operation == "resend")
            {
                store.ResendCode(reference, form["email"].ToString().Trim());
                return Results.LocalRedirect("/account?result=sent");
            }
            if (operation is "login" or "register" or "verify")
            {
                if (operation != "verify" && context.User.Identity?.IsAuthenticated == true) return Results.StatusCode(403);
                var user = operation == "verify"
                    ? store.VerifyGuest(context.User, reference, form["code"].ToString().Trim())
                    : store.CustomerLoginFor(form["username"].ToString(), form["password"].ToString(), operation == "register");
                if (user == null) return Results.LocalRedirect("/account?result=" + (operation == "verify" ? "code" : "login"));
                if (user != context.User)
                    await context.SignInAsync("Customer", user, new AuthenticationProperties
                    {
                        ExpiresUtc = DateTimeOffset.UtcNow.AddHours(user.IsInRole("Guest") ? 1 : 8),
                        AllowRefresh = false
                    });
                return Results.LocalRedirect("/account");
            }
            var result = store.CustomerDecision(context.User, operation, form);
            if (result == "forbidden") return Results.StatusCode(403);
            return Results.LocalRedirect("/account?result=" + result);
        }).RequireRateLimiting("customer-actions");
    }
}
