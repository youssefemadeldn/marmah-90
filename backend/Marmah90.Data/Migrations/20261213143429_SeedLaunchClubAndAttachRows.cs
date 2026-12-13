using Marmah90.Data.Tenancy;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Marmah90.Data.Migrations;

/// <summary>
/// M2: seed the launch club and its pitch, and point every existing row at them.
///
/// Hand-written, because EF cannot infer data movement. The ids come from
/// <see cref="LaunchTenant"/> so the migration, the seeder and the configuration cannot disagree
/// about which club the rows belong to.
///
/// This overwrites whatever club assignment exists. That is acceptable precisely because the data
/// is test data: the platform is pre-launch and there is nothing here whose previous owner
/// matters. On a database with real bookings this would be the most dangerous statement in the
/// plan, and it is why the careful backfill version stays behind "once real clubs are booking".
/// </summary>
public partial class _20261213143429_SeedLaunchClubAndAttachRows : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        var clubId = LaunchTenant.ClubId.ToString();
        var pitchId = LaunchTenant.PitchId.ToString();
        var now = new DateTime(2026, 12, 13, 0, 0, 0, DateTimeKind.Utc);

        migrationBuilder.InsertData(
            table: "Clubs",
            columns: new[]
            {
                "Id", "Name", "NameAr", "LogoUrl", "Description", "AddressLine", "City", "Latitude", "Longitude",
                "ContactPhone", "Status", "CommissionRate", "SettingsJson", "CreatedAt", "UpdatedAt",
            },
            values: new object[]
            {
                LaunchTenant.ClubId, LaunchTenant.Name, LaunchTenant.NameAr, null, null, null, null, null, null,
                LaunchTenant.ContactPhone, "ACTIVE", null, null, now, now,
            });

        migrationBuilder.InsertData(
            table: "Pitches",
            columns: new[] { "Id", "ClubId", "Name", "NameAr", "IsActive", "CreatedAt" },
            values: new object[]
            {
                LaunchTenant.PitchId, LaunchTenant.ClubId, LaunchTenant.PitchName, LaunchTenant.PitchNameAr, true, now,
            });

        migrationBuilder.Sql($"UPDATE \"Slots\" SET \"ClubId\" = '{clubId}', \"PitchId\" = '{pitchId}';");
        migrationBuilder.Sql($"UPDATE \"Bookings\" AS b SET \"ClubId\" = s.\"ClubId\" FROM \"Slots\" AS s WHERE b.\"SlotId\" = s.\"Id\";");
        migrationBuilder.Sql($"UPDATE \"Bookings\" SET \"ClubId\" = '{clubId}' WHERE \"ClubId\" IS NULL;");
        migrationBuilder.Sql($"UPDATE \"PitchSettings\" SET \"ClubId\" = '{clubId}';");
        migrationBuilder.Sql($"UPDATE \"Announcements\" SET \"ClubId\" = '{clubId}';");
        migrationBuilder.Sql($"UPDATE \"VenueBookingRecords\" SET \"ClubId\" = '{clubId}';");
        migrationBuilder.Sql($"UPDATE \"AspNetUsers\" SET \"ClubId\" = '{clubId}' WHERE \"Role\" = 'Admin';");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        // The columns go back to null rather than trying to un-insert rows that other rows now
        // point at. M1 drops the columns entirely, which is the real undo.
        migrationBuilder.Sql("UPDATE \"Slots\" SET \"ClubId\" = NULL, \"PitchId\" = NULL;");
        migrationBuilder.Sql("UPDATE \"Bookings\" SET \"ClubId\" = NULL;");
        migrationBuilder.Sql("UPDATE \"PitchSettings\" SET \"ClubId\" = NULL;");
        migrationBuilder.Sql("UPDATE \"Announcements\" SET \"ClubId\" = NULL;");
        migrationBuilder.Sql("UPDATE \"VenueBookingRecords\" SET \"ClubId\" = NULL;");
        migrationBuilder.Sql("UPDATE \"AspNetUsers\" SET \"ClubId\" = NULL;");

        migrationBuilder.DeleteData(table: "Pitches", keyColumn: "Id", keyValue: LaunchTenant.PitchId);
        migrationBuilder.DeleteData(table: "Clubs", keyColumn: "Id", keyValue: LaunchTenant.ClubId);
    }
}
