using System.Globalization;
using System.Text.Json.Serialization;
using Marmah90.Data.Contexts;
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
builder.Services.AddDbContext<Marmah90DbContext>(options => options.UseNpgsql(connectionString));

builder.Services.AddApplicationServices(builder.Configuration);
builder.Services.AddIdentityService(builder.Configuration);
builder.Services.AddRateLimiting(builder.Configuration);
builder.Services.AddSwaggerDocumentation();
if (builder.Environment.IsDevelopment()) builder.Services.AddHttpLogging(_ => { });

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
    await BootstrapSeeder.SeedAsync(bootstrapScope.ServiceProvider, app.Configuration, app.Logger);
    app.UseHsts();
}

app.UseMiddleware<SecurityHeadersMiddleware>();
app.UseHttpsRedirection();
app.UseCors();
app.UseExceptionHandler("/error");
app.UseMiddleware<ExceptionMiddleware>();
app.UseRateLimiter();
app.UseRequestLocalization();
app.UseAuthentication();
app.UseAuthorization();

app.Map("/error", () => Results.Json(new { success = false, errorCode = "SERVER_ERROR", message = "Something went wrong." },
    statusCode: StatusCodes.Status500InternalServerError));
app.MapControllers();

app.Run();

public partial class Program;
