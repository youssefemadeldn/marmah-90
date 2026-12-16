using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Marmah90.Data.Migrations;

/// <inheritdoc />
public partial class _20261216121827_AddMediaAssets : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<string>(
            name: "AvatarUrl",
            table: "AspNetUsers",
            type: "text",
            nullable: true);

        migrationBuilder.CreateTable(
            name: "MediaAssets",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                OwnerType = table.Column<int>(type: "integer", nullable: false),
                OwnerId = table.Column<Guid>(type: "uuid", nullable: false),
                ClubId = table.Column<Guid>(type: "uuid", nullable: true),
                Surface = table.Column<int>(type: "integer", nullable: false),
                Key = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: false),
                ContentType = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                Bytes = table.Column<int>(type: "integer", nullable: false),
                SortOrder = table.Column<int>(type: "integer", nullable: false),
                Status = table.Column<int>(type: "integer", nullable: false),
                CreatedByUserId = table.Column<Guid>(type: "uuid", nullable: false),
                CreatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                RemovedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                RemovedByUserId = table.Column<Guid>(type: "uuid", nullable: true)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_MediaAssets", x => x.Id);
            });

        migrationBuilder.CreateIndex(
            name: "IX_MediaAssets_Key",
            table: "MediaAssets",
            column: "Key",
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_MediaAssets_OwnerType_OwnerId_Surface_Status",
            table: "MediaAssets",
            columns: new[] { "OwnerType", "OwnerId", "Surface", "Status" });
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "MediaAssets");

        migrationBuilder.DropColumn(
            name: "AvatarUrl",
            table: "AspNetUsers");
    }
}
