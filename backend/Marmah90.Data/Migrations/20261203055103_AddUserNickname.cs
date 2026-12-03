using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Marmah90.Data.Migrations;

/// <inheritdoc />
public partial class _20261203055103_AddUserNickname : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<string>(
            name: "Nickname",
            table: "AspNetUsers",
            type: "character varying(20)",
            maxLength: 20,
            nullable: true);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropColumn(
            name: "Nickname",
            table: "AspNetUsers");
    }
}
