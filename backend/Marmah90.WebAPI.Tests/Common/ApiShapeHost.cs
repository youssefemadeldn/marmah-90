using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;

namespace Marmah90.WebAPI.Tests.Common;

/// <summary>
/// A real HTTP host over the real pipeline, on a SQLite file, with a fixed clock and a fixed data
/// set. Every id and every timestamp is written down here, so two runs of the same code produce the
/// same bytes and two different commits can be compared byte for byte.
/// </summary>
public sealed class ApiShapeHost : WebApplicationFactory<Program>
{
    public static readonly Guid PlayerId = Guid.Parse("11111111-1111-4111-8111-111111111111");
    public static readonly Guid AdminId = Guid.Parse("22222222-2222-4222-8222-222222222222");

    private static readonly DateOnly Today = new(2026, 12, 5);
    private static readonly DateOnly Tomorrow = new(2026, 12, 6);

    private readonly string _databasePath =
        Path.Combine(Path.GetTempPath(), $"marmah-shape-{Guid.NewGuid():N}.db");

    public FakeClock Clock { get; } = new();

    /// <summary>Captures what the app sends, so a test can sign in as an admin it provisioned.</summary>
    public FakeEmailSender Email { get; } = new();

    /// <summary>The club the seeded admin belongs to, which is also the launch club.</summary>
    public Guid ClubIdForTests => Marmah90.Data.Tenancy.LaunchTenant.ClubId;

    public string PlayerToken { get; private set; } = string.Empty;
    public string AdminToken { get; private set; } = string.Empty;

    public static DateOnly TodayDate => Today;

    public static DateOnly TomorrowDate => Tomorrow;

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Production");

        // Everything the app reads while it builds (the connection string, the JWT key, the tenancy
        // ids) is read before ConfigureAppConfiguration has run, so it goes in as host settings.
        builder.UseSetting("ConnectionStrings:Marmah90DB", "Host=127.0.0.1;Database=shape;Username=shape;Password=shape");
        builder.UseSetting("Jwt:Key", "api-shape-key-api-shape-key-123456");
        builder.UseSetting("Jwt:Issuer", "Marmah90");
        builder.UseSetting("Jwt:Audience", "Marmah90.Clients");
        builder.UseSetting("Tenancy:LaunchClubId", "3f7c1a52-9b4e-4d3a-8c11-6a0b5e2d7001");
        builder.UseSetting("Tenancy:LaunchPitchId", "3f7c1a52-9b4e-4d3a-8c11-6a0b5e2d7002");

        CreateSchema();

        builder.ConfigureTestServices(services =>
        {
            // The app registered the Npgsql provider; both its options and its options configuration
            // have to go, or EF sees two providers in one container.
            services.RemoveAll<DbContextOptions<Marmah90DbContext>>();
            services.RemoveAll<Microsoft.EntityFrameworkCore.Infrastructure.IDbContextOptionsConfiguration<Marmah90DbContext>>();
            services.RemoveAll<Marmah90DbContext>();
            services.AddDbContext<Marmah90DbContext>(o => o.UseSqlite($"DataSource={_databasePath}"));

            services.RemoveAll<IClock>();
            services.AddSingleton<IClock>(Clock);
            // The app starts four background services that write to the database on timers (slot
            // top-up, hold expiry, reminders, announcement dispatch). A byte-identical API test
            // cannot have a job inserting a slot while it reads one, so they are not started here.
            services.RemoveAll<Microsoft.Extensions.Hosting.IHostedService>();

            services.RemoveAll<IEmailSender>();
            services.AddSingleton<IEmailSender>(Email);
            services.RemoveAll<IPushSender>();
            services.AddSingleton<IPushSender>(new FakePushSender());
            services.RemoveAll<ISlotLiveBroadcaster>();
            services.AddSingleton<ISlotLiveBroadcaster>(new FakeLiveBroadcaster());
        });
    }

    // The host seeds on startup, so the tables have to exist before it builds.
    private void CreateSchema()
    {
        var services = new ServiceCollection();
        services.AddDbContext<Marmah90DbContext>(o => o.UseSqlite($"DataSource={_databasePath}"));
        services.AddScoped<IClubContext, ClubContext>();
        using var provider = services.BuildServiceProvider();
        using var scope = provider.CreateScope();
        scope.ServiceProvider.GetRequiredService<Marmah90DbContext>().Database.EnsureCreated();
    }

    /// <summary>A token for an account a test added itself, so a test can act as a third person.</summary>
    public string TokenFor(AppUser user) => TokenService().CreateAccessToken(user);

    /// <summary>Writes the fixed data set and mints the two tokens.</summary>
    public void Seed()
    {
        using var scope = Services.CreateScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();

        // The fixture owns the slot, booking and history tables: whatever a startup seeder left
        // behind is cleared first, in raw SQL, so the response depends on this data set and nothing
        // else and the clearing cannot be reordered against the inserts.
        db.Database.ExecuteSqlRaw("DELETE FROM \"VenueBookingRecords\"");
        db.Database.ExecuteSqlRaw("DELETE FROM \"Bookings\"");
        db.Database.ExecuteSqlRaw("DELETE FROM \"Slots\"");

        if (db.Users.Any(u => u.Id == PlayerId))
        {
            var existingPlayer = db.Users.First(u => u.Id == PlayerId);
            var existingAdmin = db.Users.First(u => u.Id == AdminId);
            var existingTokens = TokenService();
            PlayerToken = existingTokens.CreateAccessToken(existingPlayer);
            AdminToken = existingTokens.CreateAccessToken(existingAdmin);
        }

        // The venue label comes from the club row now, so the fixture's club carries it and the
        // pitch.json fixture proves the endpoint's contract did not move with the column.
        var club = db.Clubs.First(x => x.Id == LaunchTenant.ClubId);
        club.Name = "Marmah 90";
        club.NameAr = null;

        var settings = db.PitchSettings.First(x => x.ClubId == LaunchTenant.ClubId);
        settings.OpenTime = new TimeOnly(15, 0);
        settings.CloseTime = new TimeOnly(2, 0);
        settings.SlotMinutes = 90;
        settings.DefaultPrice = 200m;
        settings.HoldMinutes = 10;
        settings.TimeZoneId = "Africa/Cairo";
        settings.ContactPhone = "0112 4505002";
        settings.ReminderMinutesBefore = 60;
        settings.PlayerCancelMinutes = 10;
        settings.BookingWindowDays = 14;
        settings.MaxActiveHoldsPerPlayer = 1;
        settings.MaxUpcomingBookingsPerPlayer = 3;

        var player = new AppUser
        {
            Id = PlayerId, UserName = "player@example.test", NormalizedUserName = "PLAYER@EXAMPLE.TEST",
            Email = "player@example.test", NormalizedEmail = "PLAYER@EXAMPLE.TEST", EmailConfirmed = true,
            FullName = "Shape Player", PhoneNumber = "+201001234567", Role = UserRole.PLAYER,
            PreferredLanguage = AppLanguage.Ar, SecurityStamp = "shape", ConcurrencyStamp = "shape",
        };
        var admin = new AppUser
        {
            Id = AdminId, UserName = "admin@example.test", NormalizedUserName = "ADMIN@EXAMPLE.TEST",
            Email = "admin@example.test", NormalizedEmail = "ADMIN@EXAMPLE.TEST", EmailConfirmed = true,
            FullName = "Shape Admin", PhoneNumber = "+201007654321", Role = UserRole.CLUB_ADMIN,
            ClubId = LaunchTenant.ClubId, PreferredLanguage = AppLanguage.Ar,
            SecurityStamp = "shape", ConcurrencyStamp = "shape",
        };
        if (!db.Users.Any(u => u.Id == PlayerId)) db.Users.AddRange(player, admin);

        var slots = new List<Slot>();
        var index = 0;
        var seen = new HashSet<DateTime>();
        // The whole generated window is seeded, so the slot endpoints find every start already
        // present and generation inserts nothing: the response then depends only on this data.
        for (var day = 0; day <= 21; day++)
        foreach (var (startsAt, endsAt) in PitchClock.SlotTimesFor(Today.AddDays(day), settings))
        {
            if (!seen.Add(startsAt)) continue;
            index++;
            slots.Add(new Slot
            {
                Id = SlotId(index), ClubId = LaunchTenant.ClubId, PitchId = LaunchTenant.PitchId,
                BusinessDate = Today.AddDays(day), StartsAt = startsAt, EndsAt = endsAt, Price = settings.DefaultPrice,
                CreatedAt = new DateTime(2026, 11, 28, 9, 0, 0, DateTimeKind.Utc),
            });
        }
        db.Slots.AddRange(slots);

        db.Bookings.AddRange(
            new Booking
            {
                Id = BookingId(1), SlotId = slots[0].Id, ClubId = LaunchTenant.ClubId, UserId = PlayerId,
                CustomerName = player.FullName, CustomerPhone = player.PhoneNumber,
                Status = BookingStatus.Confirmed, PriceAtBooking = slots[0].Price,
                CreatedAt = new DateTime(2026, 12, 4, 10, 0, 0, DateTimeKind.Utc),
                ConfirmedAt = new DateTime(2026, 12, 4, 10, 2, 0, DateTimeKind.Utc),
            },
            new Booking
            {
                Id = BookingId(2), SlotId = slots[1].Id, ClubId = LaunchTenant.ClubId, UserId = PlayerId,
                CustomerName = player.FullName, CustomerPhone = player.PhoneNumber,
                Status = BookingStatus.Cancelled, CancelledBy = CancelledBy.Player,
                PriceAtBooking = slots[1].Price,
                CreatedAt = new DateTime(2026, 12, 3, 8, 0, 0, DateTimeKind.Utc),
                CancelledAt = new DateTime(2026, 12, 3, 8, 5, 0, DateTimeKind.Utc),
            },
            new Booking
            {
                Id = BookingId(3), SlotId = slots[2].Id, ClubId = LaunchTenant.ClubId,
                CustomerName = "Walk-in Customer", CustomerPhone = "+201009998877",
                Status = BookingStatus.Confirmed, PriceAtBooking = slots[2].Price, CreatedByAdmin = true,
                CreatedAt = new DateTime(2026, 12, 4, 12, 0, 0, DateTimeKind.Utc),
                ConfirmedAt = new DateTime(2026, 12, 4, 12, 0, 0, DateTimeKind.Utc),
            });

        db.SaveChanges();

        var tokens = TokenService();
        PlayerToken = tokens.CreateAccessToken(player);
        AdminToken = tokens.CreateAccessToken(admin);
    }

    // Minted against the real clock: the app validates the token with the real one, while the data
    // and the endpoints run on the fixed clock.
    private static Marmah90.Services.Infrastructure.JwtTokenService TokenService()
        => new(
            Microsoft.Extensions.Options.Options.Create(new Marmah90.Services.Infrastructure.JwtOptions
            {
                Key = "api-shape-key-api-shape-key-123456",
                Issuer = "Marmah90",
                Audience = "Marmah90.Clients",
                AccessMinutes = 15,
                RefreshDays = 30,
            }),
            new Marmah90.Services.Infrastructure.SystemClock());

    private static Guid SlotId(int index) => Guid.Parse($"aaaaaaaa-0000-4000-8000-{index:D12}");

    private static Guid BookingId(int index) => Guid.Parse($"bbbbbbbb-0000-4000-8000-{index:D12}");
}
