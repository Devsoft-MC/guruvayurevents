using System.Net.Mail;
using System.Security.Claims;
using Microsoft.AspNetCore.Antiforgery;
using Npgsql;

namespace GuruvayurEvents.Web.Demo;

public record DirectoryCustomer(long Id, string Name, string Mobile, string Email, string Revision, long Bookings);
public record PastBooking(string Reference, string Status, decimal? Amount, string Currency, string Services, DateTime Created);

public sealed partial class DemoStore
{
    private static Guid StaffStamp(ClaimsPrincipal actor) =>
        Guid.Parse(actor.FindFirstValue(ClaimTypes.NameIdentifier)!);

    public (List<DirectoryCustomer> People, List<PastBooking> History) SearchCustomers(
        ClaimsPrincipal actor, long id, string term, int page)
    {
        using var connection = StaffConnection();
        using var command = new NpgsqlCommand("SELECT * FROM local_demo.customer_list($1,$2,$3,$4,$5)", connection);
        command.Parameters.AddWithValue(StaffStamp(actor));
        command.Parameters.AddWithValue(id);
        command.Parameters.AddWithValue(term);
        var digits = term.All(c => char.IsAsciiDigit(c) || " +()-".Contains(c))
            ? new string(term.Where(char.IsAsciiDigit).ToArray()) : "";
        if (digits.StartsWith("00", StringComparison.Ordinal)) digits = digits[2..];
        else if (digits.Length == 11 && digits.StartsWith('0')) digits = digits[1..];
        command.Parameters.AddWithValue(digits);
        command.Parameters.AddWithValue((page - 1L) * 25);
        List<DirectoryCustomer> people = [];
        List<PastBooking> history = [];
        using (var rows = command.ExecuteReader())
            while (rows.Read()) people.Add(new(rows.GetInt64(0), rows.GetString(1), rows.GetString(2),
                rows.GetString(3), rows.GetString(4), rows.GetInt64(5)));
        if (id > 0 && people.Count == 1)
        {
            using var bookings = new NpgsqlCommand("SELECT * FROM local_demo.customer_history($1,$2)", connection);
            bookings.Parameters.AddWithValue(StaffStamp(actor));
            bookings.Parameters.AddWithValue(id);
            using var rows = bookings.ExecuteReader();
            while (rows.Read()) history.Add(new(rows.GetString(0), rows.GetString(1),
                rows.IsDBNull(2) ? null : rows.GetDecimal(2), rows.GetString(3), rows.GetString(4), rows.GetDateTime(5)));
        }
        return (people, history);
    }

    internal long SaveCustomer(ClaimsPrincipal actor, long id, IFormCollection form)
    {
        var name = form["name"].ToString().Trim();
        var email = form["email"].ToString().Trim();
        var raw = form["mobile"].ToString().Trim();
        if (name.Length is 0 or > 180 || name.Any(char.IsControl) || email.Length > 254 ||
            email.Length > 0 && (!MailAddress.TryCreate(email, out var address) || address.Address != email) ||
            raw.Length > 30 || raw.Any(c => !char.IsAsciiDigit(c) && !" +()-".Contains(c))) return -2;
        var mobile = new string(raw.Where(c => char.IsAsciiDigit(c) || c == '+').ToArray());
        if (mobile.StartsWith("00", StringComparison.Ordinal)) mobile = "+" + mobile[2..];
        if (!mobile.StartsWith('+'))
        {
            if (mobile.Length == 11 && mobile.StartsWith('0')) mobile = mobile[1..];
            if (mobile.Length == 10) mobile = "91" + mobile;
            if (mobile.Length != 12 || !mobile.StartsWith("91", StringComparison.Ordinal)) return -2;
            mobile = "+" + mobile;
        }
        if (mobile.StartsWith("+91", StringComparison.Ordinal) && mobile.Length != 13) return -2;
        using var connection = StaffConnection();
        using var command = new NpgsqlCommand("SELECT local_demo.customer_save($1,$2,$3,$4,$5,$6)", connection);
        command.Parameters.AddWithValue(StaffStamp(actor));
        command.Parameters.AddWithValue(id);
        command.Parameters.AddWithValue(form["revision"].ToString());
        command.Parameters.AddWithValue(name);
        command.Parameters.AddWithValue(mobile);
        command.Parameters.AddWithValue(email);
        return (long)command.ExecuteScalar()!;
    }
}

internal static class StaffCustomerRoutes
{
    public static void MapStaffCustomers(this WebApplication app)
    {
        app.MapPost("/admin/customers/save", async (HttpContext context, IAntiforgery csrf, DemoStore store) =>
        {
            if (!context.User.HasStaffAccount() || !StaffAccessRules.PageAllowed(context.User.Role(), "customers"))
                return Results.StatusCode(403);
            if (!await csrf.IsRequestValidAsync(context)) return Results.BadRequest();
            var form = await context.Request.ReadFormAsync();
            if (!long.TryParse(form["id"], out var id) || id < 0) return Results.BadRequest();
            var saved = store.SaveCustomer(context.User, id, form);
            if (saved == -1) return Results.StatusCode(403);
            var result = saved switch { -2 => "contact", -3 => "existing", -4 => "stale", _ => "saved" };
            return Results.LocalRedirect($"/admin/customers?customer={(saved > 0 ? saved : id)}&result={result}");
        }).RequireRateLimiting("staff-changes");
    }
}
