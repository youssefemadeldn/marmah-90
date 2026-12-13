using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Tenancy;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace Marmah90.WebAPI.Tests.Migrations;

/// <summary>
/// Applies the real migrations to a throwaway PostgreSQL database. The test host uses
/// EnsureCreated(), so without this the migration set would only ever be exercised on staging.
///
/// It is not skipped: an unconfigured database is a failing test, not a passing one. CI supplies
/// MARMAH_TEST_POSTGRES from a PostgreSQL service container.
/// </summary>
public class MigrationSmokeTests
{
    private const string EnvironmentVariable = "MARMAH_TEST_POSTGRES";

    private static string BaseConnectionString
        => Environment.GetEnvironmentVariable(EnvironmentVariable)
           ?? throw new InvalidOperationException(
               $"{EnvironmentVariable} is not set. This test applies the real migrations to a real " +
               "PostgreSQL database and does not skip when there is none: set it to a connection " +
               "string such as Host=localhost;Port=5432;Username=postgres;Password=postgres;Database=postgres");

    [Fact]
    public async Task The_real_migrations_apply_cleanly_and_leave_the_schema_the_plan_describes()
    {
        var databaseName = "marmah_smoke_" + Guid.NewGuid().ToString("N")[..12];
        var admin = new NpgsqlConnectionStringBuilder(BaseConnectionString);

        await using (var maintenance = new NpgsqlConnection(admin.ConnectionString))
        {
            await maintenance.OpenAsync();
            await using var create = new NpgsqlCommand($"CREATE DATABASE \"{databaseName}\"", maintenance);
            await create.ExecuteNonQueryAsync();
        }

        var testConnection = new NpgsqlConnectionStringBuilder(BaseConnectionString) { Database = databaseName };

        try
        {
            var clubContext = new ClubContext();
            clubContext.SetCrossTenant(true);

            var options = new DbContextOptionsBuilder<Marmah90DbContext>()
                .UseNpgsql(testConnection.ConnectionString)
                .Options;

            await using var context = new Marmah90DbContext(options, clubContext);
            await context.Database.MigrateAsync();

            await using var connection = new NpgsqlConnection(testConnection.ConnectionString);
            await connection.OpenAsync();

            // One club, ACTIVE, and its pitch: M2 inserted both.
            (await ScalarAsync(connection, "SELECT count(*) FROM \"Clubs\"")).Should().Be(1);
            (await ScalarAsync(connection, "SELECT \"Status\" FROM \"Clubs\"")).Should().Be("ACTIVE");
            (await ScalarAsync(connection, "SELECT count(*) FROM \"Pitches\"")).Should().Be(1);
            (await ScalarAsync(connection, $"SELECT count(*) FROM \"Pitches\" WHERE \"ClubId\" = '{LaunchTenant.ClubId}'"))
                .Should().Be(1);

            // Every tenant column is required.
            foreach (var (table, column) in new[]
                     {
                         ("Slots", "ClubId"), ("Slots", "PitchId"), ("Bookings", "ClubId"),
                         ("PitchSettings", "ClubId"), ("Announcements", "ClubId"), ("VenueBookingRecords", "ClubId"),
                     })
            {
                (await ScalarAsync(connection,
                        "SELECT is_nullable FROM information_schema.columns " +
                        $"WHERE table_name = '{table}' AND column_name = '{column}'"))
                    .Should().Be("NO", $"{table}.{column} is a tenant key and must be required");
            }

            // AspNetUsers.ClubId stays nullable in phase B: the role and club constraint is phase C.
            (await ScalarAsync(connection,
                    "SELECT is_nullable FROM information_schema.columns " +
                    "WHERE table_name = 'AspNetUsers' AND column_name = 'ClubId'"))
                .Should().Be("YES");

            // Uniqueness moved to the pitch, and the global index is gone.
            (await ScalarAsync(connection,
                    "SELECT count(*) FROM pg_indexes WHERE indexname = 'IX_Slots_PitchId_StartsAt'"))
                .Should().Be(1);
            (await ScalarAsync(connection,
                    "SELECT count(*) FROM pg_indexes WHERE indexname = 'IX_Slots_StartsAt'"))
                .Should().Be(0);

            // The alternate key and the composite foreign key the plan asks for.
            (await ScalarAsync(connection,
                    "SELECT count(*) FROM pg_constraint WHERE conname = 'AK_Slots_Id_ClubId'"))
                .Should().Be(1);
            (await ScalarAsync(connection,
                    "SELECT count(*) FROM pg_constraint WHERE contype = 'f' " +
                    "AND conrelid = '\"Bookings\"'::regclass " +
                    "AND pg_get_constraintdef(oid) LIKE '%\"SlotId\", \"ClubId\"%'"))
                .Should().Be(1);
        }
        finally
        {
            NpgsqlConnection.ClearAllPools();
            await using var maintenance = new NpgsqlConnection(admin.ConnectionString);
            await maintenance.OpenAsync();
            await using var drop = new NpgsqlCommand($"DROP DATABASE IF EXISTS \"{databaseName}\" WITH (FORCE)", maintenance);
            await drop.ExecuteNonQueryAsync();
        }
    }

    private static async Task<object?> ScalarAsync(NpgsqlConnection connection, string sql)
    {
        await using var command = new NpgsqlCommand(sql, connection);
        return await command.ExecuteScalarAsync();
    }
}
