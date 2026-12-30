using GuruvayurEvents.Web.Demo;
using GuruvayurEvents.Web.Components;
using Microsoft.AspNetCore.HttpOverrides;

var builder = WebApplication.CreateBuilder(args);

var demo = builder.Environment.IsDevelopment() && builder.Configuration.GetValue<bool>("LocalDemo:Enabled");
if (demo)
{
    builder.Services.AddMemoryCache();
    builder.Services.AddAuthentication("LocalDemo").AddCookie("LocalDemo", options =>
    {
        options.Cookie.Name = "Guruvayur.DemoStaff";
        options.Cookie.Path = "/admin";
        options.Cookie.SameSite = SameSiteMode.Lax;
        options.ExpireTimeSpan = TimeSpan.FromDays(14);
    });
    builder.WebHost.UseUrls("http://127.0.0.1:5100");
    builder.Services.AddSingleton(new DemoStore(Path.Combine(builder.Environment.ContentRootPath,
        "artifacts", "local-demo.json"), builder.Configuration.GetRequiredSection("InHouse").Get<InHouseServices>()
        ?? throw new InvalidOperationException("In-house services must be configured.")));
}

builder.Services.AddRazorComponents();
builder.Services.AddHealthChecks();
builder.Services.Configure<ForwardedHeadersOptions>(options =>
{
    options.ForwardedHeaders = ForwardedHeaders.XForwardedFor
        | ForwardedHeaders.XForwardedProto
        | ForwardedHeaders.XForwardedHost;
    options.KnownIPNetworks.Clear();
    options.KnownProxies.Clear();
});

var app = builder.Build();

if (demo)
{
    app.UseLocalDemo();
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

if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/error", createScopeForErrors: true);
    app.UseHsts();
}

app.UseAntiforgery();

app.MapStaticAssets();
app.MapRazorComponents<App>();
app.MapHealthChecks("/health/live");

app.Run();

