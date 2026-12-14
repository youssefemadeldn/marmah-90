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

            // AspNetUsers.ClubId stays nullable for the whole design: a player and a super admin
            // belong to no single club. What changed in phase C is that the row's role decides
            // whether it is required.
            (await ScalarAsync(connection,
                    "SELECT is_nullable FROM information_schema.columns " +
                    "WHERE table_name = 'AspNetUsers' AND column_name = 'ClubId'"))
                .Should().Be("YES");

            // The role and club constraint, added after the rename in the same migration.
            (await ScalarAsync(connection,
                    "SELECT count(*) FROM pg_constraint WHERE conname = 'CK_AspNetUsers_Role_Club'"))
                .Should().Be(1);

            // The three columns Register Your Club writes onto the club row.
            foreach (var column in new[] { "ContactName", "ContactEmail", "Note" })
            {
                (await ScalarAsync(connection,
                        "SELECT count(*) FROM information_schema.columns " +
                        $"WHERE table_name = 'Clubs' AND column_name = '{column}'"))
                    .Should().Be(1, $"Clubs.{column} carries what the applicant typed");
            }

            // M3: the venue name left the settings row for the club row.
            foreach (var column in new[] { "Name", "NameAr" })
            {
                (await ScalarAsync(connection,
                        "SELECT count(*) FROM information_schema.columns " +
                        $"WHERE table_name = 'PitchSettings' AND column_name = '{column}'"))
                    .Should().Be(0, $"PitchSettings.{column} is gone; the club row carries the name");
            }

            // A club admin belongs to exactly one club; a player and a super admin belong to none.
            // The two illegal shapes are refused by the database, not only by the application.
            (await TryInsertUserAsync(connection, "CLUB_ADMIN", null)).Should().NotBeNull()
                .And.Subject.As<PostgresException>().SqlState.Should().Be(PostgresErrorCodes.CheckViolation);
            (await TryInsertUserAsync(connection, "PLAYER", LaunchTenant.ClubId)).Should().NotBeNull()
                .And.Subject.As<PostgresException>().SqlState.Should().Be(PostgresErrorCodes.CheckViolation);
            (await TryInsertUserAsync(connection, "SUPER_ADMIN", LaunchTenant.ClubId)).Should().NotBeNull()
                .And.Subject.As<PostgresException>().SqlState.Should().Be(PostgresErrorCodes.CheckViolation);
            (await TryInsertUserAsync(connection, "CLUB_ADMIN", LaunchTenant.ClubId)).Should().BeNull();
            (await TryInsertUserAsync(connection, "PLAYER", null)).Should().BeNull();
            (await TryInsertUserAsync(connection, "SUPER_ADMIN", null)).Should().BeNull();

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

    // Inserts the minimum an Identity row needs, then removes it again. Every column the entity
    // declares NOT NULL is named here: a column left out raises a not-null violation, which would
    // mask the check constraint this test is about. Returns the exception the database raised, or
    // null when the row was accepted.
    private static async Task<Exception?> TryInsertUserAsync(NpgsqlConnection connection, string role, Guid? clubId)
    {
        var id = Guid.NewGuid();
        var club = clubId is { } value ? $"'{value}'" : "NULL";
        var sql =
            "INSERT INTO \"AspNetUsers\" (\"Id\",\"FullName\",\"Role\",\"ClubId\",\"UserName\"," +
            "\"NormalizedUserName\",\"Email\",\"NormalizedEmail\",\"EmailConfirmed\",\"PasswordHash\"," +
            "\"SecurityStamp\",\"ConcurrencyStamp\",\"PhoneNumberConfirmed\",\"TwoFactorEnabled\"," +
            "\"LockoutEnabled\",\"AccessFailedCount\",\"IsBlocked\",\"PreferredLanguage\",\"CreatedAt\"," +
            "\"NotifyAnnouncements\",\"NotifyOffers\",\"NotifyScheduleChanges\") VALUES " +
            $"('{id}','Smoke {role}','{role}',{club},'smoke{id:N}@example.test','SMOKE{id:N}@EXAMPLE.TEST'," +
            $"'smoke{id:N}@example.test','SMOKE{id:N}@EXAMPLE.TEST',true,'x','x','x',false,false,true,0," +
            "false,0,now(),true,true,true)";
        try
        {
            await using var insert = new NpgsqlCommand(sql, connection);
            await insert.ExecuteNonQueryAsync();
            await using var delete = new NpgsqlCommand($"DELETE FROM \"AspNetUsers\" WHERE \"Id\" = '{id}'", connection);
            await delete.ExecuteNonQueryAsync();
            return null;
        }
        catch (PostgresException ex)
        {
            return ex;
        }
    }

    private static async Task<object?> ScalarAsync(NpgsqlConnection connection, string sql)
    {
        await using var command = new NpgsqlCommand(sql, connection);
        return await command.ExecuteScalarAsync();
    }
}
