using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Authentication;
using System.Security.Cryptography;
using System.Net;
using System.Security.Claims;
using Microsoft.AspNetCore.Antiforgery;

namespace GuruvayurEvents.Web.Demo;

public static class LocalDemo
{
    public static bool IsLocal(HttpContext context)
    {
        var request = context.Request;
        return context.Connection.RemoteIpAddress is { } ip && IPAddress.IsLoopback(ip)
            && request.Host.Host is "127.0.0.1" or "localhost" or "[::1]"
            && !request.Headers.Keys.Any(h => h.Equals("Forwarded", StringComparison.OrdinalIgnoreCase)
                || h.StartsWith("X-Forwarded-", StringComparison.OrdinalIgnoreCase));
    }

    public static void UseDemo(this WebApplication app, bool hosted)
    {
        app.Use(async (context, next) =>
        {
            if (hosted ? !context.Request.IsHttps : !IsLocal(context))
            {
                context.Response.StatusCode = StatusCodes.Status403Forbidden;
                return;
            }
            context.Response.Headers.CacheControl = "no-store";
            context.Response.Headers["X-Robots-Tag"] = "noindex, nofollow";
            await next(context);
        });

        app.UseAuthentication();
        var store = app.Services.GetRequiredService<DemoStore>();
        app.Use(async (context, next) =>
        {
            if (!context.Request.Path.StartsWithSegments("/admin", out var rest))
            {
                await next(context);
                return;
            }
            var user = context.User;
            var valid = user.Identity?.AuthenticationType == "LocalDemo" && (hosted
                ? user.IsInRole(StaffAccessRules.Owner) && user.FindFirstValue(ClaimTypes.NameIdentifier) == "preview-admin"
                : store.CurrentStaff(user));
            if (!valid)
            {
                if (user.Identity?.IsAuthenticated == true) await context.SignOutAsync("LocalDemo");
                if (HttpMethods.IsGet(context.Request.Method)) context.Response.Redirect("/staff-access");
                else context.Response.StatusCode = StatusCodes.Status404NotFound;
                return;
            }
            if (!hosted && store.UsesPostgres && !user.HasStaffAccount() &&
                rest.Value is not ("/staff" or "/staff/setup-owner" or "/sign-out"))
            {
                if (HttpMethods.IsGet(context.Request.Method)) context.Response.Redirect("/admin/staff");
                else context.Response.StatusCode = StatusCodes.Status403Forbidden;
                return;
            }
            if (!HttpMethods.IsPost(context.Request.Method))
            {
                var section = rest.Value?.Trim('/') ?? "";
                var home = StaffAccessRules.Home(user.Role());
                if (section == "" && home != "/admin")
                {
                    context.Response.Redirect(home);
                    return;
                }
                if (!StaffAccessRules.PageAllowed(user.Role(), section) || hosted && section == "staff"
                    || section == "customers" && !store.UsesPostgres
                    || section == "account" && !user.HasStaffAccount())
                {
                    context.Response.StatusCode = StatusCodes.Status403Forbidden;
                    return;
                }
            }
            await next(context);
        });

        if (hosted) MapHostedLogin(app);
        else
        {
            MapLocalShortcut(app);
            MapStaffAccounts(app);
            if (store.UsesPostgres) app.MapStaffCustomers();
        }

        app.MapPost("/admin/sign-out", async (HttpContext context, IAntiforgery antiforgery) =>
        {
            if (!await antiforgery.IsRequestValidAsync(context)) return Results.BadRequest();
            await context.SignOutAsync("LocalDemo");
            return Results.LocalRedirect("/");
        });

        app.MapPost("/services/{key}/request", async (string key, HttpContext context,
            IAntiforgery antiforgery, DemoStore store) =>
        {
            var service = DemoService.All.FirstOrDefault(s => s.Key == key);
            if (service == null) return Results.NotFound();
            if (!await antiforgery.IsRequestValidAsync(context)) return Results.BadRequest();
            var form = await context.Request.ReadFormAsync();
            var result = store.CustomerRequest(service, form);
            return Results.LocalRedirect($"/services/{service.Key}?result={result}");
        });

        app.MapPost("/admin/action/{operation}", async (string operation, HttpContext context,
            IAntiforgery antiforgery, DemoStore store) =>
        {
            if (!await antiforgery.IsRequestValidAsync(context)) return Results.BadRequest();
            var form = await context.Request.ReadFormAsync();
            var service = DemoService.All.FirstOrDefault(s => s.Key == form["service"].ToString());
            var section = operation switch
            {
                "vendor-login" or "listing-approve" or "listing-return" or "vendor" or "profile" or "pause" or "resume" or "approve" => "/vendors",
                "hall-request" => "/halls",
                "makeup-request" => "/makeup",
                "photo-request" or "photo-stage" => "/photography",
                "catering-request" or "catering-stage" => "/catering",
                "room" or "rate" => "/rooms",
                "request" or "confirm" or "cancel" => "/bookings",
                "trip-stage" or "trip-request" or "fleet-add" or "fleet-pause" or "fleet-resume" => "/tours",
                "flower-stage" or "flower-request" => "/flowers",
                "paid" or "service-paid" => "/payments",
                "service-request" when service != null => "/" + service.Key,
                "service-quote" or "service-keep" or "keep" or "service-confirm" or "service-cancel" => "/bookings",
                _ => ""
            };
            if (hosted && operation is ("vendor-login" or "listing-approve" or "listing-return")) return Results.StatusCode(403);
            var result = store.StaffAction(context.User, operation, form, hosted);
            if (result == "forbidden") return Results.StatusCode(403);
            return Results.LocalRedirect($"/admin{section}?result={result}");
        });
    }

    private static void MapStaffAccounts(WebApplication app)
    {
        app.MapPost("/staff-login", async (HttpContext context, IAntiforgery antiforgery, DemoStore store) =>
        {
            if (!await antiforgery.IsRequestValidAsync(context)) return Results.BadRequest();
            var form = await context.Request.ReadFormAsync();
            var user = store.Login(form["username"].ToString(), form["password"].ToString());
            if (user == null) return Results.LocalRedirect("/staff-access?failed=true");
            await context.SignInAsync("LocalDemo", user, new AuthenticationProperties
            {
                ExpiresUtc = DateTimeOffset.UtcNow.AddHours(8), AllowRefresh = false
            });
            return Results.LocalRedirect(StaffAccessRules.Home(user.Role()));
        }).RequireRateLimiting("staff-login");

        app.MapPost("/admin/staff/{operation}", async (string operation, HttpContext context,
            IAntiforgery antiforgery, DemoStore store) =>
        {
            if (!await antiforgery.IsRequestValidAsync(context)) return Results.BadRequest();
            var result = store.ChangeStaff(context.User, operation, await context.Request.ReadFormAsync());
            if (result == "forbidden") return Results.StatusCode(403);
            if (operation is "change-password" or "setup-owner")
            {
                if (result != "saved") return Results.LocalRedirect(
                    (operation == "setup-owner" ? "/admin/staff?result=" : "/admin/account?result=") + result);
                await context.SignOutAsync("LocalDemo");
                return Results.LocalRedirect(operation == "setup-owner" ? "/staff-access?created=true" : "/staff-access?changed=true");
            }
            return Results.LocalRedirect("/admin/staff?result=" + result);
        }).RequireRateLimiting("staff-changes");
    }

    private static void MapHostedLogin(WebApplication app)
    {
        const string username = "admin";
        var hasher = new PasswordHasher<string>();
        var expected = app.Configuration["HostedDemo:PasswordHash"]
            ?? throw new InvalidOperationException("Missing preview password hash.");

        app.MapPost("/staff-login", async (HttpContext context, IAntiforgery antiforgery) =>
        {
            if (!await antiforgery.IsRequestValidAsync(context)) return Results.BadRequest();
            var form = await context.Request.ReadFormAsync();
            var password = form["password"].ToString();
            if (form["username"].ToString() != username || password.Length is 0 or > 256 ||
                hasher.VerifyHashedPassword(username, expected, password) == PasswordVerificationResult.Failed)
                return Results.LocalRedirect("/staff-access?expired=true");
            var identity = new ClaimsIdentity(
                [new Claim(ClaimTypes.NameIdentifier, "preview-admin"), new Claim(ClaimTypes.Name, username),
                 new Claim(ClaimTypes.Role, "Administrator")], "LocalDemo");
            await context.SignInAsync("LocalDemo", new ClaimsPrincipal(identity));
            return Results.LocalRedirect("/admin");
        }).RequireRateLimiting("staff-login");
    }

    private static void MapLocalShortcut(WebApplication app)
    {
        // Only the local operator has this shortcut. Never expose the token in a URL.
        var secret = Convert.ToHexString(RandomNumberGenerator.GetBytes(32));
        var directory = Directory.CreateDirectory(Path.Combine(app.Environment.ContentRootPath, "artifacts"));
        var shortcut = Path.Combine(directory.FullName, "staff.html");
        File.WriteAllText(shortcut, $$"""
            <!doctype html><html lang="en"><meta charset="utf-8"><title>Guruvayur Events staff</title>
            <style>body{background:#fff8eb;color:#681c32;text-align:center;margin:15vh auto;font:18px system-ui}
            button{padding:1em 2em;color:white;background:#176b58;border:0;border-radius:8px;font:inherit}</style>
            <h1>Guruvayur Events</h1><p>Private staff shortcut · Local demo</p>
            <form method="post" action="http://127.0.0.1:5100/demo-staff">
            <input type="hidden" name="key" value="{{secret}}">
            <button>Open staff dashboard</button></form></html>
            """);
        if (!OperatingSystem.IsWindows())
            File.SetUnixFileMode(shortcut, UnixFileMode.UserRead | UnixFileMode.UserWrite);

        app.MapPost("/demo-staff", async (HttpContext context) =>
        {
            if (!app.Services.GetRequiredService<DemoStore>().NeedsOwner || !context.Request.HasFormContentType || (await context.Request.ReadFormAsync())["key"].ToString() != secret)
                return Results.LocalRedirect("/staff-access?expired=true");
            var identity = new ClaimsIdentity(
                [new Claim(ClaimTypes.NameIdentifier, "local-demo"), new Claim(ClaimTypes.Name, "Demo Admin"),
                 new Claim(ClaimTypes.Role, "Administrator")], "LocalDemo");
            await context.SignInAsync("LocalDemo", new ClaimsPrincipal(identity), new AuthenticationProperties { IsPersistent = true });
            return Results.LocalRedirect("/admin");
        });
    }
}
