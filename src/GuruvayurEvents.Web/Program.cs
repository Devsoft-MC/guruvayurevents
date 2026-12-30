using Microsoft.AspNetCore.RateLimiting;
using GuruvayurEvents.Web.Demo;
using GuruvayurEvents.Web.Components;
using Microsoft.AspNetCore.HttpOverrides;

var builder = WebApplication.CreateBuilder(args);

var hosted = builder.Environment.IsStaging() && builder.Configuration.GetValue<bool>("HostedDemo:Enabled");
var local = builder.Environment.IsDevelopment() && builder.Configuration.GetValue<bool>("LocalDemo:Enabled");
if (hosted)
{
    builder.Services.AddRateLimiter(options =>
    {
        options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
        options.AddFixedWindowLimiter("staff-login", limit =>
        {
            limit.PermitLimit = 15;
            limit.Window = TimeSpan.FromMinutes(1);
        });
    });
}
if (local || hosted)
{
    builder.Services.AddMemoryCache();
    builder.Services.AddAuthentication("LocalDemo").AddCookie("LocalDemo", options =>
    {
        options.Cookie.Name = "Guruvayur.DemoStaff";
        options.Cookie.Path = "/admin";
        options.Cookie.SameSite = SameSiteMode.Lax;
        options.ExpireTimeSpan = hosted ? TimeSpan.FromHours(4) : TimeSpan.FromDays(14);
        if (hosted) options.Cookie.SecurePolicy = CookieSecurePolicy.Always;
    });
    if (local) builder.WebHost.UseUrls("http://127.0.0.1:5100");
    builder.Services.AddSingleton(new DemoStore(Path.Combine(builder.Environment.ContentRootPath,
        "artifacts", hosted ? "hosted-demo.json" : "local-demo.json"), builder.Configuration.GetRequiredSection("InHouse").Get<InHouseServices>()
        ?? throw new InvalidOperationException("In-house services must be configured.")));
}

builder.Services.AddRazorComponents();
builder.Services.AddHealthChecks();
builder.Services.Configure<ForwardedHeadersOptions>(options =>
{
    if (hosted) options.ForwardedHeaders = ForwardedHeaders.XForwardedProto;
    else options.ForwardedHeaders = ForwardedHeaders.XForwardedFor
        | ForwardedHeaders.XForwardedProto
        | ForwardedHeaders.XForwardedHost;
    options.KnownIPNetworks.Clear();
    options.KnownProxies.Clear();
});

var app = builder.Build();

if (local || hosted)
{
    if (hosted)
    {
        app.UseExceptionHandler("/error");
        // The container port is loopback-only and Nginx terminates HTTPS.
        app.UseForwardedHeaders();
        app.UseRateLimiter();
    }
    app.UseDemo(hosted);
    app.UseBaskets();
}
else
{
    app.UseForwardedHeaders();
    app.Use(async (context, next) =>
    {
        if (context.Request.Path.StartsWithSegments("/admin"))
        {
            context.Response.StatusCode = StatusCodes.Status404NotFound;
            return;
        }
        await next(context);
    });
}

if (!hosted && !app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/error", createScopeForErrors: true);
    app.UseHsts();
}

app.UseAntiforgery();

app.MapStaticAssets();
app.MapRazorComponents<App>();
app.MapHealthChecks("/health/live");

app.Run();

