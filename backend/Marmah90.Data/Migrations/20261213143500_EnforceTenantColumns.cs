using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Marmah90.Data.Migrations;

/// <inheritdoc />
public partial class _20261213143500_EnforceTenantColumns : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropForeignKey(
            name: "FK_Bookings_Slots_SlotId",
            table: "Bookings");

        migrationBuilder.DropIndex(
            name: "IX_Slots_StartsAt",
            table: "Slots");

        migrationBuilder.AlterColumn<Guid>(
            name: "ClubId",
            table: "VenueBookingRecords",
            type: "uuid",
            nullable: false,
            defaultValue: new Guid("00000000-0000-0000-0000-000000000000"),
            oldClrType: typeof(Guid),
            oldType: "uuid",
            oldNullable: true);

        migrationBuilder.AlterColumn<Guid>(
            name: "PitchId",
            table: "Slots",
            type: "uuid",
            nullable: false,
            defaultValue: new Guid("00000000-0000-0000-0000-000000000000"),
            oldClrType: typeof(Guid),
            oldType: "uuid",
            oldNullable: true);

        migrationBuilder.AlterColumn<Guid>(
            name: "ClubId",
            table: "Slots",
            type: "uuid",
            nullable: false,
            defaultValue: new Guid("00000000-0000-0000-0000-000000000000"),
            oldClrType: typeof(Guid),
            oldType: "uuid",
            oldNullable: true);

        migrationBuilder.AlterColumn<Guid>(
            name: "ClubId",
            table: "PitchSettings",
            type: "uuid",
            nullable: false,
            defaultValue: new Guid("00000000-0000-0000-0000-000000000000"),
            oldClrType: typeof(Guid),
            oldType: "uuid",
            oldNullable: true);

        migrationBuilder.AlterColumn<Guid>(
            name: "ClubId",
            table: "Bookings",
            type: "uuid",
            nullable: false,
            defaultValue: new Guid("00000000-0000-0000-0000-000000000000"),
            oldClrType: typeof(Guid),
            oldType: "uuid",
            oldNullable: true);

        migrationBuilder.AlterColumn<Guid>(
            name: "ClubId",
            table: "Announcements",
            type: "uuid",
            nullable: false,
            defaultValue: new Guid("00000000-0000-0000-0000-000000000000"),
            oldClrType: typeof(Guid),
            oldType: "uuid",
            oldNullable: true);

        migrationBuilder.AddUniqueConstraint(
            name: "AK_Slots_Id_ClubId",
            table: "Slots",
            columns: new[] { "Id", "ClubId" });

        migrationBuilder.CreateIndex(
            name: "IX_Bookings_SlotId_ClubId",
            table: "Bookings",
            columns: new[] { "SlotId", "ClubId" });

        migrationBuilder.AddForeignKey(
            name: "FK_Bookings_Slots_SlotId_ClubId",
            table: "Bookings",
            columns: new[] { "SlotId", "ClubId" },
            principalTable: "Slots",
            principalColumns: new[] { "Id", "ClubId" },
            onDelete: ReferentialAction.Restrict);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropForeignKey(
            name: "FK_Bookings_Slots_SlotId_ClubId",
            table: "Bookings");

        migrationBuilder.DropUniqueConstraint(
            name: "AK_Slots_Id_ClubId",
            table: "Slots");

        migrationBuilder.DropIndex(
            name: "IX_Bookings_SlotId_ClubId",
            table: "Bookings");

        migrationBuilder.AlterColumn<Guid>(
            name: "ClubId",
            table: "VenueBookingRecords",
            type: "uuid",
            nullable: true,
            oldClrType: typeof(Guid),
            oldType: "uuid");

        migrationBuilder.AlterColumn<Guid>(
            name: "PitchId",
            table: "Slots",
            type: "uuid",
            nullable: true,
            oldClrType: typeof(Guid),
            oldType: "uuid");

        migrationBuilder.AlterColumn<Guid>(
            name: "ClubId",
            table: "Slots",
            type: "uuid",
            nullable: true,
            oldClrType: typeof(Guid),
            oldType: "uuid");

        migrationBuilder.AlterColumn<Guid>(
            name: "ClubId",
            table: "PitchSettings",
            type: "uuid",
            nullable: true,
            oldClrType: typeof(Guid),
            oldType: "uuid");

        migrationBuilder.AlterColumn<Guid>(
            name: "ClubId",
            table: "Bookings",
            type: "uuid",
            nullable: true,
            oldClrType: typeof(Guid),
            oldType: "uuid");

        migrationBuilder.AlterColumn<Guid>(
            name: "ClubId",
            table: "Announcements",
            type: "uuid",
            nullable: true,
            oldClrType: typeof(Guid),
            oldType: "uuid");

        migrationBuilder.CreateIndex(
            name: "IX_Slots_StartsAt",
            table: "Slots",
            column: "StartsAt",
            unique: true);

        migrationBuilder.AddForeignKey(
            name: "FK_Bookings_Slots_SlotId",
            table: "Bookings",
            column: "SlotId",
            principalTable: "Slots",
            principalColumn: "Id",
            onDelete: ReferentialAction.Restrict);
    }
}
