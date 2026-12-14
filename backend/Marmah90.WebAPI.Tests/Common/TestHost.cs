using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Services.Abstractions;
using Marmah90.WebAPI.Extensions;
using Marmah90.WebAPI.Helpers;
using Microsoft.AspNetCore.Identity;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging;

namespace Marmah90.WebAPI.Tests.Common;

public class FakeClock : IClock
{
    public DateTime UtcNow { get; set; } = new(2026, 12, 5, 12, 0, 0, DateTimeKind.Utc);
    public void Advance(TimeSpan by) => UtcNow += by;
}

public class FakeEmailSender : IEmailSender
{
    public List<(string Email, string Link)> Sent { get; } = [];

    /// <summary>Temporary passwords handed to club admins, kept so a test can sign in as them.</summary>
    public List<(string Email, string Club, string Password)> TemporaryPasswords { get; } = [];

    public Task SendPasswordResetAsync(string toEmail, string fullName, string resetLink, bool arabic,
        CancellationToken ct = default)
    {
        Sent.Add((toEmail, resetLink));
        return Task.CompletedTask;
    }

    public Task SendTemporaryPasswordAsync(string toEmail, string fullName, string clubName,
        string temporaryPassword, CancellationToken ct = default)
    {
        TemporaryPasswords.Add((toEmail, clubName, temporaryPassword));
        return Task.CompletedTask;
    }
}

public class FakePushSender : IPushSender
{
    public List<(IReadOnlyCollection<string> Tokens, string Title)> Sent { get; } = [];
    public List<(string Topic, IReadOnlyDictionary<string, string> Data)> TopicMessages { get; } = [];

    public Task<PushResult> SendAsync(IReadOnlyCollection<string> fcmTokens, string title, string body,
        IReadOnlyDictionary<string, string> data, CancellationToken ct = default)
    {
        Sent.Add((fcmTokens, title));
        return Task.FromResult(PushResult.Empty);
    }

    public Task SendToTopicAsync(string topic, IReadOnlyDictionary<string, string> data, CancellationToken ct = default)
    {
        TopicMessages.Add((topic, data));
        return Task.CompletedTask;
    }
}

public class FakeLiveBroadcaster : ISlotLiveBroadcaster
{
    public List<(Guid ClubId, DateOnly Date)> Broadcasts { get; } = [];

    public Task BroadcastAsync(Guid clubId, DateOnly businessDate, CancellationToken ct = default)
    {
        Broadcasts.Add((clubId, businessDate));
        return Task.CompletedTask;
    }
}

// In-memory SQLite keeps the real schema, including the partial unique index on active bookings.
public sealed class TestHost : IAsyncDisposable
{
    private readonly SqliteConnection _connection = new("DataSource=:memory:");
    public ServiceProvider Root { get; }
    public FakeClock Clock { get; } = new();
    public FakeEmailSender Email { get; } = new();
    public FakePushSender Push { get; } = new();
    public FakeLiveBroadcaster Live { get; } = new();

    public TestHost()
    {
        _connection.Open();

        var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["Jwt:Key"] = "test-key-test-key-test-key-test-key-1234",
            ["AppLinks:PasswordResetUrl"] = "https://example.test/reset",
        }).Build();

        var services = new ServiceCollection();
        services.AddLogging();
        services.AddLocalization();
        services.AddDbContext<Marmah90DbContext>(o => o.UseSqlite(_connection));
        services.AddApplicationServices(config);
        services.AddIdentityService(config);
        // Every scope in the suite starts cross-tenant, the way a player request and a background
        // job run, so a test keeps seeing the rows it seeds. A test that proves isolation sets the
        // club on the context it resolves, which is what a club admin request does.
        services.AddScoped<IClubContext>(_ =>
        {
            var context = new ClubContext();
            context.SetClub(LaunchTenant.ClubId);
            context.SetCrossTenant(true);
            return context;
        });
        services.AddSingleton<IClock>(Clock);
        services.AddSingleton<IEmailSender>(Email);
        services.AddSingleton<IPushSender>(Push);
        services.AddSingleton<ISlotLiveBroadcaster>(Live);
        Root = services.BuildServiceProvider();

        using var scope = Root.CreateScope();
        scope.ServiceProvider.GetRequiredService<Marmah90DbContext>().Database.EnsureCreated();
        // The seed runs cross-tenant, as the real one does.
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        db.Clubs.Add(new Club
        {
            Id = LaunchTenant.ClubId,
            Name = LaunchTenant.Name,
            NameAr = LaunchTenant.NameAr,
            ContactPhone = LaunchTenant.ContactPhone,
            Status = ClubStatus.ACTIVE,
        });
        db.Pitches.Add(new Pitch
        {
            Id = LaunchTenant.PitchId,
            ClubId = LaunchTenant.ClubId,
            Name = LaunchTenant.PitchName,
            NameAr = LaunchTenant.PitchNameAr,
        });
        db.PitchSettings.Add(new PitchSettings
        {
            Id = Guid.NewGuid(),
            ClubId = LaunchTenant.ClubId,
            Name = LaunchTenant.Name,
            NameAr = LaunchTenant.NameAr,
            ContactPhone = LaunchTenant.ContactPhone,
        });
        db.SaveChanges();
    }

    /// <summary>The club every test row belongs to.</summary>
    public Guid ClubId => LaunchTenant.ClubId;

    public IServiceScope Scope() => Root.CreateScope();

    public async Task<T> Run<T>(Func<IServiceProvider, Task<T>> action)
    {
        await using var scope = Root.CreateAsyncScope();
        return await action(scope.ServiceProvider);
    }

    public async Task<AppUser> AddUserAsync(string name = "Player One", UserRole role = UserRole.PLAYER, string? email = null, string? nickname = null, Guid? clubId = null)
    {
        await using var scope = Root.CreateAsyncScope();
        var userManager = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
        var user = new AppUser
        {
            Id = Guid.NewGuid(),
            FullName = name,
            Nickname = nickname,
            Email = email ?? $"{Guid.NewGuid():N}@example.test",
            PhoneNumber = "+201001234567",
            Role = role,
            ClubId = clubId,
        };
        user.UserName = user.Email;
        (await userManager.CreateAsync(user, "Passw0rd-ok")).Succeeded.Should().BeTrue();
        return user;
    }

    public async Task<List<Slot>> GenerateTodayAsync(int days = 1)
    {
        await using var scope = Root.CreateAsyncScope();
        var slots = scope.ServiceProvider.GetRequiredService<Marmah90.Services.Services.SlotService.ISlotService>();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var settings = await db.PitchSettings.FirstAsync(x => x.ClubId == LaunchTenant.ClubId);
        var today = Marmah90.Services.Helper.PitchClock.TodayBusinessDate(Clock.UtcNow, settings);
        await slots.EnsureGeneratedAsync(LaunchTenant.PitchId, today, today.AddDays(days - 1));
        return await db.Slots.OrderBy(s => s.StartsAt).ToListAsync();
    }

    public async ValueTask DisposeAsync()
    {
        await Root.DisposeAsync();
        await _connection.DisposeAsync();
    }
}
