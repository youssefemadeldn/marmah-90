using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Marmah90.Data.Migrations;

/// <inheritdoc />
public partial class _20261214070436_DropPitchSettingsVenueName : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropColumn(
            name: "Name",
            table: "PitchSettings");

        migrationBuilder.DropColumn(
            name: "NameAr",
            table: "PitchSettings");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<string>(
            name: "Name",
            table: "PitchSettings",
            type: "character varying(100)",
            maxLength: 100,
            nullable: false,
            defaultValue: "");

        migrationBuilder.AddColumn<string>(
            name: "NameAr",
            table: "PitchSettings",
            type: "character varying(100)",
            maxLength: 100,
            nullable: true);
    }
}
