using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Marmah90.Data.Migrations;

/// <summary>
/// Adds the venue's own record of a booking: the slot, the day and the price, with
/// no user foreign key and no personal field, so a player deleting their account
/// removes the personal booking rows and leaves the venue's history alone.
///
/// The migration also carries every booking that already exists into the new
/// table, so the venue's numbers do not start from zero. One row per booking, with
/// the status it has now; a Held booking carries over as Held and is updated when
/// it is confirmed, cancelled or expired.
/// </summary>
[DbContext(typeof(Contexts.Marmah90DbContext))]
[Migration("20261208110000_AddVenueBookingRecords")]
public partial class _20261208110000_AddVenueBookingRecords : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "VenueBookingRecords",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                BookingId = table.Column<Guid>(type: "uuid", nullable: false),
                SlotId = table.Column<Guid>(type: "uuid", nullable: false),
                BusinessDate = table.Column<DateOnly>(type: "date", nullable: false),
                StartsAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                EndsAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                Price = table.Column<decimal>(type: "numeric(10,2)", precision: 10, scale: 2, nullable: false),
                Status = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                CreatedByAdmin = table.Column<bool>(type: "boolean", nullable: false),
                RecordedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                UpdatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
            },
            constraints: table => table.PrimaryKey("PK_VenueBookingRecords", x => x.Id));

        migrationBuilder.CreateIndex(
            name: "IX_VenueBookingRecords_BookingId",
            table: "VenueBookingRecords",
            column: "BookingId",
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_VenueBookingRecords_BusinessDate",
            table: "VenueBookingRecords",
            column: "BusinessDate");

        // Backfill. The slot's date and times are copied, not joined, so the record
        // still says which day it was on after the slot is gone; the price is the
        // one the booking was made at. Nothing about the person is copied, because
        // there is no column here to copy it into.
        migrationBuilder.Sql("""
            INSERT INTO "VenueBookingRecords"
                ("Id", "BookingId", "SlotId", "BusinessDate", "StartsAt", "EndsAt",
                 "Price", "Status", "CreatedByAdmin", "RecordedAt", "UpdatedAt")
            SELECT gen_random_uuid(), b."Id", b."SlotId", s."BusinessDate", s."StartsAt",
                   s."EndsAt", b."PriceAtBooking", b."Status", b."CreatedByAdmin",
                   now(), now()
            FROM "Bookings" AS b
            JOIN "Slots" AS s ON s."Id" = b."SlotId"
            ON CONFLICT ("BookingId") DO NOTHING;
            """);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(name: "VenueBookingRecords");
    }
}
