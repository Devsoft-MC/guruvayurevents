using Microsoft.AspNetCore.RateLimiting;
using GuruvayurEvents.Web.Demo;
using GuruvayurEvents.Web.Components;
using Microsoft.AspNetCore.HttpOverrides;

var builder = WebApplication.CreateBuilder(args);

var hosted = builder.Environment.IsStaging() && builder.Configuration.GetValue<bool>("HostedDemo:Enabled");
var local = builder.Environment.IsDevelopment() && builder.Configuration.GetValue<bool>("LocalDemo:Enabled");
var live = builder.Environment.IsProduction() && builder.Configuration.GetValue<bool>("Enquiries:Enabled");
if (local || hosted || live)
{
    builder.Services.AddRateLimiter(options =>
    {
        options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
        options.AddPolicy("enquiry-submit", context =>
            System.Threading.RateLimiting.RateLimitPartition.GetFixedWindowLimiter(
                context.Connection.RemoteIpAddress?.ToString() ?? "unknown",
                _ => new() { PermitLimit = 10, Window = TimeSpan.FromMinutes(1) }));
        options.AddFixedWindowLimiter("customer-actions", limit =>
        {
            limit.PermitLimit = 60;
            limit.Window = TimeSpan.FromMinutes(1);
        });
        options.AddFixedWindowLimiter("vendor-actions", limit =>
        {
            limit.PermitLimit = 60;
            limit.Window = TimeSpan.FromMinutes(1);
        });
        options.AddFixedWindowLimiter("staff-changes", limit =>
        {
            limit.PermitLimit = 30;
            limit.Window = TimeSpan.FromMinutes(1);
        });
        options.AddFixedWindowLimiter("staff-login", limit =>
        {
            limit.PermitLimit = 15;
            limit.Window = TimeSpan.FromMinutes(1);
        });
    });
}
if (live) builder.AddLiveEnquiries();
if (local || hosted)
{
    builder.Services.AddSingleton<IEnquiryStore>(services => services.GetRequiredService<DemoStore>());
    builder.Services.AddMemoryCache();
    builder.Services.AddAuthentication("LocalDemo").AddCookie("LocalDemo", options =>
    {
        options.Cookie.Name = local && builder.Configuration.GetValue<bool>("LocalDemo:Postgres")
            ? "Guruvayur.DevStaff" : "Guruvayur.DemoStaff";
        options.Cookie.Path = "/admin";
        options.Cookie.SameSite = SameSiteMode.Lax;
        options.ExpireTimeSpan = hosted ? TimeSpan.FromHours(4) : TimeSpan.FromDays(14);
        if (hosted) options.Cookie.SecurePolicy = CookieSecurePolicy.Always;
    });
    if (local) builder.Services.AddAuthentication().AddCookie("Vendor", options =>
    {
        options.Cookie.Name = "Guruvayur.Vendor";
        options.Cookie.Path = "/vendor";
        options.Cookie.SameSite = SameSiteMode.Lax;
        options.ExpireTimeSpan = TimeSpan.FromHours(8);
        options.SlidingExpiration = false;
    });
    if (local) builder.Services.AddAuthentication().AddCookie("Customer", options =>
    {
        options.Cookie.Name = "Guruvayur.Customer";
        options.Cookie.Path = "/";
        options.Cookie.SameSite = SameSiteMode.Lax;
        options.SlidingExpiration = false;
    });
    if (local) builder.WebHost.UseUrls("http://127.0.0.1:5100");
    var postgres = local && builder.Configuration.GetValue<bool>("LocalDemo:Postgres")
        ? new DemoDatabase(builder.Configuration["LocalDemo:Passfile"]
            ?? throw new InvalidOperationException("LocalDemo:Passfile is required for PostgreSQL."))
        : null;
    builder.Services.AddSingleton(new DemoStore(Path.Combine(builder.Environment.ContentRootPath,
        "artifacts", hosted ? "hosted-demo.json" : "local-demo.json"), builder.Configuration.GetRequiredSection("InHouse").Get<InHouseServices>()
        ?? throw new InvalidOperationException("In-house services must be configured."), postgres));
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
    }
    app.UseRateLimiter();
    app.UseDemo(hosted);
    app.MapEnquiries();
    if (local)
    {
        app.UseVendorPortal();
        app.UseCustomers();
    }
    app.UseBaskets();
}
else if (live)
{
    app.UseForwardedHeaders();
    app.UseLiveEnquiries();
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

if (!local) app.Use(async (context, next) =>
{
    if (context.Request.Path.StartsWithSegments("/vendor") || context.Request.Path.StartsWithSegments("/account"))
        context.Response.StatusCode = 404;
    else await next(context);
});

app.UseAntiforgery();

app.MapStaticAssets();
app.MapRazorComponents<App>();
app.MapHealthChecks("/health/live");

app.Run();

