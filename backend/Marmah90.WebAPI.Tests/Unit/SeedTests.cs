using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.WebAPI.Extensions;
using Marmah90.WebAPI.Helpers;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Abstractions;

namespace Marmah90.WebAPI.Tests.Unit;

// The seeder runs in every environment and has to converge: a fresh database and a reseeded one
// end up identical, with one club, one pitch and one settings row.
public class SeedTests
{
    private static async Task<(SqliteConnection Connection, ServiceProvider Root)> EmptyHostAsync()
    {
        var connection = new SqliteConnection("DataSource=:memory:");
        connection.Open();

        var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["Jwt:Key"] = "test-key-test-key-test-key-test-key-1234",
            ["AppLinks:PasswordResetUrl"] = "https://example.test/reset",
        }).Build();

        var services = new ServiceCollection();
        services.AddLogging();
        services.AddLocalization();
        services.AddDbContext<Marmah90DbContext>(o => o.UseSqlite(connection));
        services.AddApplicationServices(config);
        services.AddIdentityService(config);
        var root = services.BuildServiceProvider();

        await using var scope = root.CreateAsyncScope();
        await scope.ServiceProvider.GetRequiredService<Marmah90DbContext>().Database.EnsureCreatedAsync();
        return (connection, root);
    }

    private static IConfiguration SeedConfig(params string[] emails)
    {
        var values = new Dictionary<string, string?>();
        for (var i = 0; i < emails.Length; i++)
        {
            values[$"SeedAdmins:{i}:FullName"] = $"Admin {i}";
            values[$"SeedAdmins:{i}:Email"] = emails[i];
        }
        return new ConfigurationBuilder().AddInMemoryCollection(values).Build();
    }

    [Fact]
    public async Task The_seed_makes_one_club_one_pitch_one_settings_row_and_an_admin_in_the_club()
    {
        var (connection, root) = await EmptyHostAsync();
        await using var _ = connection;
        await using var __ = root;

        var configuration = SeedConfig("admin@example.test");
        await BootstrapSeeder.SeedAsync(root, configuration, NullLogger.Instance);
        await BootstrapSeeder.SeedAsync(root, configuration, NullLogger.Instance);

        await using var scope = root.CreateAsyncScope();
        // Reading back needs the mode the seed runs in: the filters would otherwise hide the rows.
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();

        (await db.Clubs.CountAsync()).Should().Be(1);
        (await db.Pitches.CountAsync()).Should().Be(1);
        (await db.PitchSettings.CountAsync()).Should().Be(1);
        (await db.Pitches.SingleAsync()).ClubId.Should().Be(LaunchTenant.ClubId);
        (await db.PitchSettings.SingleAsync()).ClubId.Should().Be(LaunchTenant.ClubId);

        var admin = await db.Users.SingleAsync(u => u.Role == UserRole.CLUB_ADMIN);
        admin.ClubId.Should().Be(LaunchTenant.ClubId);
    }

    [Fact]
    public async Task The_seed_agrees_with_the_launch_constants_the_migration_uses()
    {
        var (connection, root) = await EmptyHostAsync();
        await using var _ = connection;
        await using var __ = root;

        await BootstrapSeeder.SeedAsync(root, SeedConfig("admin@example.test"), NullLogger.Instance);

        await using var scope = root.CreateAsyncScope();
        // Reading back needs the mode the seed runs in: the filters would otherwise hide the rows.
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var club = await db.Clubs.SingleAsync();

        club.Id.Should().Be(LaunchTenant.ClubId, "the migration and the seeder have to name the same club");
        club.Status.Should().Be(ClubStatus.ACTIVE);
        club.Name.Should().Be(LaunchTenant.Name);
        (await db.Pitches.SingleAsync()).Id.Should().Be(LaunchTenant.PitchId);
    }
}
