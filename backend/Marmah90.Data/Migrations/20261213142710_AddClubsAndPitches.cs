using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Marmah90.Data.Migrations;

/// <inheritdoc />
public partial class _20261213142710_AddClubsAndPitches : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<Guid>(
            name: "ClubId",
            table: "VenueBookingRecords",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddColumn<Guid>(
            name: "ClubId",
            table: "Slots",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddColumn<Guid>(
            name: "PitchId",
            table: "Slots",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddColumn<Guid>(
            name: "ClubId",
            table: "PitchSettings",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddColumn<Guid>(
            name: "ClubId",
            table: "Bookings",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddColumn<Guid>(
            name: "ClubId",
            table: "AspNetUsers",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddColumn<Guid>(
            name: "ClubId",
            table: "Announcements",
            type: "uuid",
            nullable: true);

        migrationBuilder.CreateTable(
            name: "Clubs",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                Name = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                NameAr = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: true),
                LogoUrl = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                Description = table.Column<string>(type: "character varying(1000)", maxLength: 1000, nullable: true),
                AddressLine = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: true),
                City = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: true),
                Latitude = table.Column<double>(type: "double precision", nullable: true),
                Longitude = table.Column<double>(type: "double precision", nullable: true),
                ContactPhone = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: true),
                Status = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                CommissionRate = table.Column<decimal>(type: "numeric(5,4)", precision: 5, scale: 4, nullable: true),
                SettingsJson = table.Column<string>(type: "jsonb", nullable: true),
                CreatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                UpdatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Clubs", x => x.Id);
            });

        migrationBuilder.CreateTable(
            name: "Pitches",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                ClubId = table.Column<Guid>(type: "uuid", nullable: false),
                Name = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                NameAr = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: true),
                IsActive = table.Column<bool>(type: "boolean", nullable: false),
                CreatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Pitches", x => x.Id);
                table.ForeignKey(
                    name: "FK_Pitches_Clubs_ClubId",
                    column: x => x.ClubId,
                    principalTable: "Clubs",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Restrict);
            });

        migrationBuilder.CreateIndex(
            name: "IX_VenueBookingRecords_ClubId",
            table: "VenueBookingRecords",
            column: "ClubId");

        migrationBuilder.CreateIndex(
            name: "IX_Slots_ClubId_BusinessDate",
            table: "Slots",
            columns: new[] { "ClubId", "BusinessDate" });

        migrationBuilder.CreateIndex(
            name: "IX_Slots_PitchId_BusinessDate",
            table: "Slots",
            columns: new[] { "PitchId", "BusinessDate" });

        migrationBuilder.CreateIndex(
            name: "IX_Slots_PitchId_StartsAt",
            table: "Slots",
            columns: new[] { "PitchId", "StartsAt" },
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_PitchSettings_ClubId",
            table: "PitchSettings",
            column: "ClubId",
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_Bookings_ClubId_Status",
            table: "Bookings",
            columns: new[] { "ClubId", "Status" });

        migrationBuilder.CreateIndex(
            name: "IX_AspNetUsers_ClubId",
            table: "AspNetUsers",
            column: "ClubId");

        migrationBuilder.CreateIndex(
            name: "IX_Announcements_ClubId_Status_ScheduledFor",
            table: "Announcements",
            columns: new[] { "ClubId", "Status", "ScheduledFor" });

        migrationBuilder.CreateIndex(
            name: "IX_Clubs_Status",
            table: "Clubs",
            column: "Status");

        migrationBuilder.CreateIndex(
            name: "IX_Pitches_ClubId",
            table: "Pitches",
            column: "ClubId");

        migrationBuilder.AddForeignKey(
            name: "FK_AspNetUsers_Clubs_ClubId",
            table: "AspNetUsers",
            column: "ClubId",
            principalTable: "Clubs",
            principalColumn: "Id",
            onDelete: ReferentialAction.Restrict);

        migrationBuilder.AddForeignKey(
            name: "FK_Bookings_Clubs_ClubId",
            table: "Bookings",
            column: "ClubId",
            principalTable: "Clubs",
            principalColumn: "Id",
            onDelete: ReferentialAction.Restrict);

        migrationBuilder.AddForeignKey(
            name: "FK_PitchSettings_Clubs_ClubId",
            table: "PitchSettings",
            column: "ClubId",
            principalTable: "Clubs",
            principalColumn: "Id",
            onDelete: ReferentialAction.Cascade);

        migrationBuilder.AddForeignKey(
            name: "FK_Slots_Clubs_ClubId",
            table: "Slots",
            column: "ClubId",
            principalTable: "Clubs",
            principalColumn: "Id",
            onDelete: ReferentialAction.Restrict);

        migrationBuilder.AddForeignKey(
            name: "FK_Slots_Pitches_PitchId",
            table: "Slots",
            column: "PitchId",
            principalTable: "Pitches",
            principalColumn: "Id",
            onDelete: ReferentialAction.Restrict);

        migrationBuilder.AddForeignKey(
            name: "FK_VenueBookingRecords_Clubs_ClubId",
            table: "VenueBookingRecords",
            column: "ClubId",
            principalTable: "Clubs",
            principalColumn: "Id",
            onDelete: ReferentialAction.Restrict);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropForeignKey(
            name: "FK_AspNetUsers_Clubs_ClubId",
            table: "AspNetUsers");

        migrationBuilder.DropForeignKey(
            name: "FK_Bookings_Clubs_ClubId",
            table: "Bookings");

        migrationBuilder.DropForeignKey(
            name: "FK_PitchSettings_Clubs_ClubId",
            table: "PitchSettings");

        migrationBuilder.DropForeignKey(
            name: "FK_Slots_Clubs_ClubId",
            table: "Slots");

        migrationBuilder.DropForeignKey(
            name: "FK_Slots_Pitches_PitchId",
            table: "Slots");

        migrationBuilder.DropForeignKey(
            name: "FK_VenueBookingRecords_Clubs_ClubId",
            table: "VenueBookingRecords");

        migrationBuilder.DropTable(
            name: "Pitches");

        migrationBuilder.DropTable(
            name: "Clubs");

        migrationBuilder.DropIndex(
            name: "IX_VenueBookingRecords_ClubId",
            table: "VenueBookingRecords");

        migrationBuilder.DropIndex(
            name: "IX_Slots_ClubId_BusinessDate",
            table: "Slots");

        migrationBuilder.DropIndex(
            name: "IX_Slots_PitchId_BusinessDate",
            table: "Slots");

        migrationBuilder.DropIndex(
            name: "IX_Slots_PitchId_StartsAt",
            table: "Slots");

        migrationBuilder.DropIndex(
            name: "IX_PitchSettings_ClubId",
            table: "PitchSettings");

        migrationBuilder.DropIndex(
            name: "IX_Bookings_ClubId_Status",
            table: "Bookings");

        migrationBuilder.DropIndex(
            name: "IX_AspNetUsers_ClubId",
            table: "AspNetUsers");

        migrationBuilder.DropIndex(
            name: "IX_Announcements_ClubId_Status_ScheduledFor",
            table: "Announcements");

        migrationBuilder.DropColumn(
            name: "ClubId",
            table: "VenueBookingRecords");

        migrationBuilder.DropColumn(
            name: "ClubId",
            table: "Slots");

        migrationBuilder.DropColumn(
            name: "PitchId",
            table: "Slots");

        migrationBuilder.DropColumn(
            name: "ClubId",
            table: "PitchSettings");

        migrationBuilder.DropColumn(
            name: "ClubId",
            table: "Bookings");

        migrationBuilder.DropColumn(
            name: "ClubId",
            table: "AspNetUsers");

        migrationBuilder.DropColumn(
            name: "ClubId",
            table: "Announcements");
    }
}
