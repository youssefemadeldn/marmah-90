using System.Globalization;
using System.Text.Json.Serialization;
using Marmah90.Data.Contexts;
using Marmah90.Data.Tenancy;
using Marmah90.WebAPI.Extensions;
using Marmah90.WebAPI.Filters;
using Marmah90.WebAPI.Helpers;
using Marmah90.WebAPI.Middleware;
using Microsoft.AspNetCore.Localization;
using Microsoft.EntityFrameworkCore;
using Serilog;

var builder = WebApplication.CreateBuilder(args);

builder.Host.UseSerilog((context, configuration) => configuration.ReadFrom.Configuration(context.Configuration).WriteTo.Console());

builder.Services.AddControllers(options => options.Filters.Add<ValidationFilter>())
    .AddJsonOptions(options => options.JsonSerializerOptions.Converters.Add(new JsonStringEnumConverter()));
builder.Services.AddApiVersioning(options => options.ReportApiVersions = true).AddMvc()
    .AddApiExplorer(options =>
    {
        options.GroupNameFormat = "'v'VVV";
        options.SubstituteApiVersionInUrl = true;
    });

builder.Services.AddLocalization();
builder.Services.Configure<RequestLocalizationOptions>(options =>
{
    var cultures = new[] { new CultureInfo("en"), new CultureInfo("ar") };
    options.DefaultRequestCulture = new RequestCulture("en");
    options.SupportedCultures = cultures;
    options.SupportedUICultures = cultures;
});

builder.Services.AddCors(options => options.AddDefaultPolicy(policy =>
{
    var origins = builder.Configuration.GetSection("Cors:Origins").Get<string[]>() ?? [];
    if (origins.Length > 0) policy.WithOrigins(origins).AllowAnyHeader().AllowAnyMethod();
}));

var connectionString = ConnectionStringResolver.Resolve(builder.Configuration);

// Tenancy: the launch club the request pipeline answers for. Phase B has one club and no club
// claim in the token, so the ids come from configuration. Outside Development a missing or
// unparsable id is a startup failure, not a warning: a request served with an empty club
// context reads nothing and writes rows that belong to no club.
var tenancySection = builder.Configuration.GetSection(TenancyOptions.Section);
var hasLaunchClub = Guid.TryParse(tenancySection[nameof(TenancyOptions.LaunchClubId)], out var launchClubId)
                    && launchClubId != Guid.Empty;
var hasLaunchPitch = Guid.TryParse(tenancySection[nameof(TenancyOptions.LaunchPitchId)], out var launchPitchId)
                     && launchPitchId != Guid.Empty;
if (!hasLaunchClub || !hasLaunchPitch)
{
    if (!builder.Environment.IsDevelopment())
        throw new InvalidOperationException(
            "Tenancy:LaunchClubId and Tenancy:LaunchPitchId must both be set to the launch club and its pitch. " +
            "Startup is refused because every request would run without a club.");
    // Development falls back to the constants the seeder and the migrations use, so a fresh
    // checkout runs with no configuration step.
    builder.Configuration[$"{TenancyOptions.Section}:{nameof(TenancyOptions.LaunchClubId)}"] = LaunchTenant.ClubId.ToString();
    builder.Configuration[$"{TenancyOptions.Section}:{nameof(TenancyOptions.LaunchPitchId)}"] = LaunchTenant.PitchId.ToString();
}
builder.Services.Configure<TenancyOptions>(builder.Configuration.GetSection(TenancyOptions.Section));

builder.Services.AddDbContext<Marmah90DbContext>(options => options.UseNpgsql(connectionString));

builder.Services.AddApplicationServices(builder.Configuration);
builder.Services.AddIdentityService(builder.Configuration);
builder.Services.AddSignalR();
// The application services register a no-op live broadcaster; this host serves the real one.
builder.Services.AddSingleton<Marmah90.Services.Abstractions.ISlotLiveBroadcaster, Marmah90.WebAPI.Hubs.SignalRSlotLiveBroadcaster>();
builder.Services.AddRateLimiting(builder.Configuration);
builder.Services.AddSwaggerDocumentation();
if (builder.Environment.IsDevelopment()) builder.Services.AddHttpLogging(_ => { });

builder.Services.Configure<Microsoft.AspNetCore.Builder.ForwardedHeadersOptions>(options =>
{
    options.ForwardedHeaders = Microsoft.AspNetCore.HttpOverrides.ForwardedHeaders.XForwardedFor
        | Microsoft.AspNetCore.HttpOverrides.ForwardedHeaders.XForwardedProto;
    options.KnownIPNetworks.Clear();
    options.KnownProxies.Clear();
});

var app = builder.Build();

app.Logger.LogInformation("Database: {Connection}", ConnectionStringResolver.Mask(connectionString));

if (app.Environment.IsDevelopment())
{
    // Migrations are applied automatically only in Development. Production runs `dotnet ef database update` as a deploy step.
    using var migrationScope = app.Services.CreateScope();
    await migrationScope.ServiceProvider.GetRequiredService<Marmah90DbContext>().Database.MigrateAsync();
    await BootstrapSeeder.SeedAsync(migrationScope.ServiceProvider, app.Configuration, app.Logger, isDevelopment: true);
    await MockDataSeeder.SeedAsync(migrationScope.ServiceProvider);

    app.UseOpenApi();
    app.UseSwaggerUi();
    app.UseHttpLogging();
}
else
{
    using var bootstrapScope = app.Services.CreateScope();
    // Opt-in: set Database__MigrateOnStartup=true so the container applies pending migrations when it starts.
    if (app.Configuration.GetValue<bool>("Database:MigrateOnStartup"))
        await bootstrapScope.ServiceProvider.GetRequiredService<Marmah90DbContext>().Database.MigrateAsync();
    await BootstrapSeeder.SeedAsync(bootstrapScope.ServiceProvider, app.Configuration, app.Logger);
    app.UseHsts();
}

// Behind a reverse proxy (Coolify/Traefik): trust X-Forwarded-* so client IPs and the https scheme are right.
app.UseForwardedHeaders();
app.UseMiddleware<SecurityHeadersMiddleware>();
app.UseHttpsRedirection();
app.UseCors();
app.UseExceptionHandler("/error");
app.UseMiddleware<ExceptionMiddleware>();
app.UseRateLimiter();
app.UseRequestLocalization();
app.UseAuthentication();
// Sets the club context before anything queries, and after authentication because the club now
// comes from the token. No-op for responses, so the API shape is unchanged.
app.UseMiddleware<TenancyMiddleware>();
app.UseAuthorization();

app.Map("/error", () => Results.Json(new { success = false, errorCode = "SERVER_ERROR", message = "Something went wrong." },
    statusCode: StatusCodes.Status500InternalServerError));
app.MapGet("/health", () => Results.Ok(new { status = "ok" }));

// Club logos. On disk, the directory comes from the store, so a mounted volume and the static route
// always agree on where the files are. In a bucket there is no local directory and nothing to serve:
// the apps load the object from the bucket's public URL instead, and this route is not mounted.
var logoLocalRoot = app.Services.GetRequiredService<Marmah90.Services.Abstractions.IClubLogoStore>().LocalRoot;
if (logoLocalRoot is not null)
{
    Directory.CreateDirectory(logoLocalRoot);
    app.UseStaticFiles(new StaticFileOptions
    {
        FileProvider = new Microsoft.Extensions.FileProviders.PhysicalFileProvider(logoLocalRoot),
        RequestPath = "/media/clubs",
        ServeUnknownFileTypes = false,
    });
}
app.MapControllers();
app.MapHub<Marmah90.WebAPI.Hubs.SlotsHub>("/hubs/slots");

app.Run();

public partial class Program;
