using System.Security.Claims;
using System.Security.Cryptography;
using System.Text.Json;
using Microsoft.AspNetCore.Antiforgery;
using Npgsql;

namespace GuruvayurEvents.Web.Demo;

public record FollowUp(DateTimeOffset At, string Actor, string Status, string Assigned, string Note);
public record Enquiry(string Reference, DateTimeOffset Created, string Name, string Phone, string[] Services,
    string When, string Guests, string Details, FollowUp[] History)
{
    public EnquiryBooking? Booking { get; init; }
    public static readonly string[] Stages = ["New", "Contacted", "Quotation Shared", "Confirmed", "Completed", "Cancelled"];

    public static Enquiry? Parse(IFormCollection form)
    {
        var name = form["name"].ToString().Trim();
        var phone = form["phone"].ToString().Trim();
        var services = DemoService.All.Where(s => form["service"].Contains(s.Key)).Select(s => s.Key).ToArray();
        var when = form["when"].ToString().Trim();
        var guests = form["guests"].ToString().Trim();
        var details = form["details"].ToString().Trim();
        var digits = new string(phone.Where(char.IsAsciiDigit).ToArray());
        if (name.Length is 0 or > 100 || name.Any(char.IsControl) || phone.Length > 30 ||
            digits.Length is < 7 or > 15 || digits.All(c => c == '0') ||
            phone.TrimStart('+').Any(c => !char.IsAsciiDigit(c) && !" ()-".Contains(c)) || phone.StartsWith("++", StringComparison.Ordinal) ||
            services.Length == 0 || services.Length != form["service"].Count || when.Length > 120 ||
            guests.Length > 0 && (!int.TryParse(guests, out var count) || count is < 1 or > 100000) ||
            details.Length > 2000 || details.Contains('\0') || when.Any(char.IsControl)) return null;
        var preferences = services.SelectMany(key => Visit.Categories[key].Options)
            .Where(option => form["choice"].Contains(option.Code)).Select(option => option.English).ToArray();
        if (preferences.Length > 0)
            details = ("Requested options: " + string.Join(", ", preferences) + "\n" + details).TrimEnd();
        return new("GE-" + Convert.ToHexString(RandomNumberGenerator.GetBytes(8)), DateTimeOffset.UtcNow,
            name, phone, services, when, guests, details, []);
    }
}

public record InboxRow(long Id, Enquiry Request, string Status, string Revision);

public interface IEnquiryStore
{
    void SubmitEnquiry(Enquiry enquiry);
    List<InboxRow> Inbox(ClaimsPrincipal actor, string stage, int page);
    string[] EnquiryStaff();
    bool FollowUpEnquiry(ClaimsPrincipal actor, long id, string revision, string stage, string assigned, string note);
}

public sealed partial class DemoStore : IEnquiryStore
{
    private readonly string inboxPath = Path.ChangeExtension(path, "enquiries.json");

    private List<InboxRow> LoadInbox() => File.Exists(inboxPath)
        ? JsonSerializer.Deserialize<List<InboxRow>>(File.ReadAllText(inboxPath)) ?? throw new InvalidDataException()
        : [];

    private void SaveInbox(List<InboxRow> rows)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(inboxPath)!);
        using (var stream = File.Create(inboxPath + ".tmp"))
        {
            if (!OperatingSystem.IsWindows()) File.SetUnixFileMode(stream.Name, UnixFileMode.UserRead | UnixFileMode.UserWrite);
            JsonSerializer.Serialize(stream, rows);
        }
        File.Move(inboxPath + ".tmp", inboxPath, true);
    }

    public void SubmitEnquiry(Enquiry enquiry)
    {
        if (UsesPostgres)
        {
            using var connection = StaffConnection();
            using var command = new NpgsqlCommand("SELECT local_demo.enquiry_submit($1)", connection);
            command.Parameters.AddWithValue(JsonSerializer.Serialize(enquiry));
            command.ExecuteNonQuery();
            return;
        }
        lock (gate)
        {
            var rows = LoadInbox();
            rows.Insert(0, new(rows.Count + 1L, enquiry, "New", Guid.NewGuid().ToString()));
            SaveInbox(rows);
        }
    }

    public List<InboxRow> Inbox(ClaimsPrincipal actor, string stage, int page)
    {
        if (!StaffAccessRules.PageAllowed(actor.Role(), "enquiries")) return [];
        var skip = (page - 1) * 25;
        if (!UsesPostgres)
        {
            lock (gate) return LoadInbox().Where(r => stage == "" || r.Status == stage).Skip(skip).Take(26).ToList();
        }
        using var connection = StaffConnection();
        using var command = new NpgsqlCommand("SELECT * FROM local_demo.enquiry_list($1,$2,$3)", connection);
        command.Parameters.AddWithValue(StaffStamp(actor));
        command.Parameters.AddWithValue(stage);
        command.Parameters.AddWithValue((long)skip);
        using var reader = command.ExecuteReader();
        List<InboxRow> rows = [];
        while (reader.Read())
            rows.Add(new(reader.GetInt64(0), JsonSerializer.Deserialize<Enquiry>(reader.GetString(1)) ??
                throw new InvalidDataException(), reader.GetString(2), reader.GetString(3)));
        return rows;
    }

    public string[] EnquiryStaff()
    {
        if (!UsesPostgres)
        {
            lock (gate) return DirectoryState.Accounts
                .Where(p => p.Active && StaffAccessRules.PageAllowed(p.Role, "enquiries"))
                .Select(p => p.Username).Order().ToArray();
        }
        using var connection = StaffConnection();
        using var command = new NpgsqlCommand("""
            SELECT username FROM local_demo.staff_directory
            WHERE is_active AND role_name IN ('Super Admin','Manager','Booking Staff')
              AND 'bookings.manage'=ANY(string_to_array(permissions,','))
            ORDER BY username
            """, connection);
        using var reader = command.ExecuteReader();
        List<string> names = [];
        while (reader.Read()) names.Add(reader.GetString(0));
        return names.ToArray();
    }

    public bool FollowUpEnquiry(ClaimsPrincipal actor, long id, string revision, string stage, string assigned, string note)
    {
        if (UsesPostgres)
        {
            using var connection = StaffConnection();
            using var command = new NpgsqlCommand("SELECT local_demo.enquiry_change($1,$2,$3,$4,$5,$6)", connection);
            command.Parameters.AddWithValue(StaffStamp(actor));
            command.Parameters.AddWithValue(id);
            foreach (var value in new[] { revision, stage, assigned, note }) command.Parameters.AddWithValue(value);
            return command.ExecuteScalar() is true;
        }
        lock (gate)
        {
            if (assigned != "" && !EnquiryStaff().Contains(assigned)) return false;
            var rows = LoadInbox();
            var index = rows.FindIndex(r => r.Id == id && r.Revision == revision);
            if (index < 0) return false;
            var item = rows[index].Request;
            var change = new FollowUp(DateTimeOffset.UtcNow, actor.Identity!.Name!, stage, assigned, note);
            rows[index] = new(id, item with { History = [..item.History, change] }, stage, Guid.NewGuid().ToString());
            SaveInbox(rows);
            return true;
        }
    }
}

public static class EnquiryRoutes
{
    public static void MapEnquiries(this WebApplication app)
    {
        app.MapPost("/enquire/submit", async (HttpContext context, IAntiforgery csrf, IEnquiryStore store) =>
        {
            if (!await csrf.IsRequestValidAsync(context)) return Results.BadRequest();
            var enquiry = Enquiry.Parse(await context.Request.ReadFormAsync());
            if (enquiry == null) return Results.BadRequest("Check your name, phone number, services and guest count. Go back to correct the form.");
            store.SubmitEnquiry(enquiry);
            context.Response.Cookies.Append("EnquiryReceipt", enquiry.Reference, new CookieOptions {
                HttpOnly = true, Secure = context.Request.IsHttps, SameSite = SameSiteMode.Lax,
                Path = "/enquire", MaxAge = TimeSpan.FromMinutes(10) });
            return Results.LocalRedirect(context.Request.Form["lang"] == "ml"
                ? "/enquire?sent=true&lang=ml" : "/enquire?sent=true");
        }).RequireRateLimiting("enquiry-submit");

        app.MapPost("/admin/enquiries/update", async (HttpContext context, IAntiforgery csrf, IEnquiryStore store) =>
        {
            if (!StaffAccessRules.PageAllowed(context.User.Role(), "enquiries")) return Results.StatusCode(403);
            if (!await csrf.IsRequestValidAsync(context)) return Results.BadRequest();
            var form = await context.Request.ReadFormAsync();
            var stage = form["stage"].ToString();
            var note = form["note"].ToString().Trim();
            var assigned = form["assigned"].ToString();
            if (!long.TryParse(form["id"], out var id) || !Enquiry.Stages.Contains(stage) ||
                note.Length > 1500 || note.Contains('\0') || assigned.Length > 40 || assigned.Any(char.IsControl))
                return Results.BadRequest();
            var saved = store.FollowUpEnquiry(context.User, id, form["revision"].ToString(), stage, assigned, note);
            return Results.LocalRedirect("/admin/enquiries?updated=" + (saved ? "yes" : "conflict"));
        }).RequireRateLimiting("staff-changes");
    }
}
