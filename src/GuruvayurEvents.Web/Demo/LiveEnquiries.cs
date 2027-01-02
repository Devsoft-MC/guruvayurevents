using System.Security.Claims;
using System.Text.Json;
using Microsoft.AspNetCore.Antiforgery;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Identity;
using Npgsql;

namespace GuruvayurEvents.Web.Demo;

// Production runs without DemoStore, test identities or the demo booking endpoints.
public sealed class LiveEnquiries(NpgsqlDataSource db, IReadOnlyDictionary<string,string> accounts, IConfiguration config) : IEnquiryStore
{
    public LiveTeam? Team { get; } = config.GetValue<bool>("Enquiries:Bookings") &&
        config["Enquiries:TeamDirectory"] != null ? new LiveTeam(config, accounts) : null;

    public bool CanAccess(ClaimsPrincipal user, string section) => Authorized(user) && section switch
    {
        "staff" or "vendors" => Team != null && Team.Owner == user.Identity!.Name,
        "customers" or "bookings" => Team != null && Bookings?.Allowed(user) == true,
        "enquiries" => true,
        _ => false
    };

    public StaffBookings? Bookings { get; } = config.GetValue<bool>("Enquiries:Bookings")
        ? new StaffBookings(db, config.GetRequiredSection("InHouse").Get<InHouseServices>()!,
            config.GetSection("Enquiries:BookingStaff").Get<string[]>() ?? [])
        : null;

    private const string Subject = "Web enquiry v1";

    public void SubmitEnquiry(Enquiry enquiry)
    {
        using var command = db.CreateCommand("""
            INSERT INTO public.customer_enquiries(subject,enquiry_text,status) VALUES ($1,$2,'New')
            """);
        command.Parameters.AddWithValue(Subject);
        command.Parameters.AddWithValue(JsonSerializer.Serialize(enquiry));
        command.ExecuteNonQuery();
    }

    public string[] EnquiryStaff() => accounts.Keys.Concat(Team?.Members.Where(m => m.Active).Select(m => m.Name) ?? []).Order().ToArray();

    public List<InboxRow> Inbox(ClaimsPrincipal actor, string stage, int page)
    {
        if (!Authorized(actor)) return [];
        using var command = db.CreateCommand("""
            SELECT id,enquiry_text,status,xmin::text FROM public.customer_enquiries
            WHERE subject=$1 AND ($2='' OR status=$2) ORDER BY id DESC LIMIT 26 OFFSET $3
            """);
        command.Parameters.AddWithValue(Subject);
        command.Parameters.AddWithValue(stage);
        command.Parameters.AddWithValue((page - 1L) * 25);
        using var reader = command.ExecuteReader();
        List<InboxRow> result = [];
        while (reader.Read())
            result.Add(new(reader.GetInt64(0), JsonSerializer.Deserialize<Enquiry>(reader.GetString(1))
                ?? throw new InvalidDataException(), reader.GetString(2), reader.GetString(3)));
        return result;
    }

    internal bool Authorized(ClaimsPrincipal actor) => actor.Identity?.AuthenticationType == "EnquiryStaff"
        && (accounts.ContainsKey(actor.Identity.Name ?? "") ||
            actor.HasClaim(c => c.Type == "team-version") && Team?.Valid(actor) == true);

    public bool FollowUpEnquiry(ClaimsPrincipal actor, long id, string revision, string stage, string assigned, string note)
    {
        if (!Authorized(actor) || !Enquiry.Stages.Contains(stage) ||
            assigned != "" && !EnquiryStaff().Contains(assigned)) return false;
        var change = new FollowUp(DateTimeOffset.UtcNow, actor.Identity!.Name!, stage, assigned, note);
        using var connection = db.OpenConnection();
        using var transaction = connection.BeginTransaction();
        using var command = connection.CreateCommand();
        command.CommandText = """
            UPDATE public.customer_enquiries SET status=$1, updated_at=now(),
                enquiry_text=jsonb_set(enquiry_text::jsonb,'{History}',
                    (enquiry_text::jsonb->'History') || $2::jsonb)::text
            WHERE id=$3 AND subject=$4 AND xmin::text=$5
            RETURNING enquiry_text::jsonb->'Booking'->>'Reference',customer_id
            """;
        command.Parameters.AddWithValue(stage);
        command.Parameters.AddWithValue(JsonSerializer.Serialize(change));
        command.Parameters.AddWithValue(id);
        command.Parameters.AddWithValue(Subject);
        command.Parameters.AddWithValue(revision);
        using var reader = command.ExecuteReader();
        if (!reader.Read()) return false;
        if (!reader.IsDBNull(0))
        {
            if (Bookings == null || !Bookings.Allowed(actor) || reader.IsDBNull(1)) return false;
            var reference = reader.GetString(0);
            var customer = reader.GetInt64(1);
            reader.Close();
            if (!StaffBookings.ChangeStatus(connection, reference, customer, stage)) return false;
        }
        else reader.Close();
        transaction.Commit();
        return true;
    }
}

public static class LiveEnquiryAccess
{
    private const string Scheme = "EnquiryStaff";

    public static void AddLiveEnquiries(this WebApplicationBuilder builder)
    {
        var config = builder.Configuration;
        var staff = config.GetRequiredSection("Enquiries:Staff").Get<Dictionary<string,string>>();
        if (staff == null || staff.Count == 0 || staff.Any(a => a.Key.Length is < 3 or > 40 || a.Value.Length < 60))
            throw new InvalidOperationException("Staff usernames and Identity password hashes are required.");
        builder.Services.AddSingleton<IReadOnlyDictionary<string,string>>(staff);
        builder.Services.AddSingleton(_ => NpgsqlDataSource.Create(config.GetConnectionString("Enquiries")
            ?? throw new InvalidOperationException("Missing enquiry database connection.")));
        builder.Services.AddSingleton<IEnquiryStore, LiveEnquiries>();
        builder.Services.AddAuthentication(Scheme).AddCookie(Scheme, options =>
        {
            options.Cookie.Name = "Guruvayur.EnquiryStaff";
            options.Cookie.Path = "/admin";
            options.Cookie.SecurePolicy = CookieSecurePolicy.Always;
            options.Cookie.SameSite = SameSiteMode.Lax;
            options.ExpireTimeSpan = TimeSpan.FromHours(4);
            options.SlidingExpiration = false;
        });
    }

    public static void UseLiveEnquiries(this WebApplication app)
    {
        var liveStore = (LiveEnquiries)app.Services.GetRequiredService<IEnquiryStore>();
        var team = liveStore.Team;
        app.UseRateLimiter();
        app.UseAuthentication();
        app.Use(async (context, next) =>
        {
            var path = context.Request.Path;
            context.Response.Headers.CacheControl = "private, no-store";
            context.Response.Headers["X-Frame-Options"] = "DENY";
            context.Response.Headers["Referrer-Policy"] = "same-origin";
            if (!context.Request.IsHttps && path != "/health/live")
            {
                context.Response.StatusCode = 403;
                return;
            }
            if (path.StartsWithSegments("/admin"))
            {
                if (!liveStore.Authorized(context.User))
                {
                    if (HttpMethods.IsGet(context.Request.Method)) context.Response.Redirect("/staff-access");
                    else context.Response.StatusCode = 403;
                    return;
                }
                if (path == "/admin") { context.Response.Redirect("/admin/enquiries"); return; }
                var section = path.Value!["/admin/".Length..].TrimEnd('/');
                if (!liveStore.CanAccess(context.User, section) && path != "/admin/enquiries/update" && path != "/admin/enquiries/book" && path != "/admin/sign-out")
                {
                    context.Response.StatusCode = 404;
                    return;
                }
            }
            if (path.StartsWithSegments("/booking") || path.StartsWithSegments("/demo-staff"))
            {
                context.Response.StatusCode = 404;
                return;
            }
            await next(context);
        });
        var accounts = app.Services.GetRequiredService<IReadOnlyDictionary<string,string>>();
        var hasher = new PasswordHasher<string>();
        app.MapPost("/staff-login", async (HttpContext context, IAntiforgery csrf) =>
        {
            if (!await csrf.IsRequestValidAsync(context)) return Results.BadRequest();
            var form = await context.Request.ReadFormAsync();
            var user = form["username"].ToString().Trim();
            var password = form["password"].ToString();
            var member = team?.Find(user);
            var known = accounts.TryGetValue(user, out var hash);
            if (!known && member != null) { known = true; hash = member.Hash; }
            if (password.Length is 0 or > 256 ||
                hasher.VerifyHashedPassword(user, hash ?? accounts.Values.First(), password) == PasswordVerificationResult.Failed || !known)
                return Results.LocalRedirect("/staff-access?expired=true");
            var identity = new ClaimsIdentity([new Claim(ClaimTypes.Name, user),
                new Claim(ClaimTypes.NameIdentifier, user), new Claim(ClaimTypes.Role, StaffAccessRules.Booking)], Scheme);
            if (member != null)
            {
                identity.AddClaim(new Claim("team-version", member.Version.ToString()));
                if (member.Booking) identity.AddClaim(new Claim("team-booking", "yes"));
            }
            await context.SignInAsync(Scheme, new ClaimsPrincipal(identity));
            return Results.LocalRedirect("/admin/enquiries");
        }).RequireRateLimiting("staff-login");
        app.MapPost("/admin/sign-out", async (HttpContext context, IAntiforgery csrf) =>
        {
            if (!await csrf.IsRequestValidAsync(context)) return Results.BadRequest();
            await context.SignOutAsync(Scheme);
            return Results.LocalRedirect("/");
        });
        app.MapPost("/admin/enquiries/book", async (HttpContext context, IAntiforgery csrf, IEnquiryStore store) =>
        {
            if (store is not LiveEnquiries live || !live.Authorized(context.User) ||
                live.Bookings is not { } bookings || !bookings.Allowed(context.User)) return Results.StatusCode(403);
            if (!await csrf.IsRequestValidAsync(context)) return Results.BadRequest();
            var saved = bookings.Convert(context.User, await context.Request.ReadFormAsync());
            return Results.LocalRedirect("/admin/enquiries?stage=Confirmed&updated=" + (saved ? "booked" : "conflict"));
        }).RequireRateLimiting("staff-changes");
        app.MapPost("/admin/{section:regex(^(staff|vendors|customers)$)}", async (string section, HttpContext context, IAntiforgery csrf) =>
        {
            if (section is not ("staff" or "vendors" or "customers") || !liveStore.CanAccess(context.User, section))
                return Results.StatusCode(403);
            if (!await csrf.IsRequestValidAsync(context)) return Results.BadRequest();
            var form = await context.Request.ReadFormAsync();
            var saved = section == "staff" ? team!.Save(form) :
                liveStore.Bookings!.SaveDirectory(section, form, context.User.Identity!.Name!);
            return Results.LocalRedirect($"/admin/{section}?result=" + (saved ? "saved" : "conflict"));
        }).RequireRateLimiting("staff-changes");
        app.MapEnquiries();
    }
}
