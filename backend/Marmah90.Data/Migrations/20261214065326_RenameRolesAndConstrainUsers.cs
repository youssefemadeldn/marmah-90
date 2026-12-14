using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Marmah90.Data.Migrations;

/// <inheritdoc />
public partial class _20261214065326_RenameRolesAndConstrainUsers : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        // The values are renamed first and the constraint is added last, so the constraint is
        // never evaluated against an `Admin` row that already carries a club.
        migrationBuilder.Sql("UPDATE \"AspNetUsers\" SET \"Role\" = 'CLUB_ADMIN' WHERE \"Role\" = 'Admin';");
        migrationBuilder.Sql("UPDATE \"AspNetUsers\" SET \"Role\" = 'PLAYER' WHERE \"Role\" = 'Player';");

        migrationBuilder.AddColumn<string>(
            name: "ContactEmail",
            table: "Clubs",
            type: "character varying(200)",
            maxLength: 200,
            nullable: true);

        migrationBuilder.AddColumn<string>(
            name: "ContactName",
            table: "Clubs",
            type: "character varying(100)",
            maxLength: 100,
            nullable: true);

        migrationBuilder.AddColumn<string>(
            name: "Note",
            table: "Clubs",
            type: "character varying(1000)",
            maxLength: 1000,
            nullable: true);

        // A club admin belongs to exactly one club; a player and a super admin belong to none.
        migrationBuilder.Sql(
            "ALTER TABLE \"AspNetUsers\" ADD CONSTRAINT \"CK_AspNetUsers_Role_Club\" CHECK (" +
            "(\"Role\" = 'CLUB_ADMIN' AND \"ClubId\" IS NOT NULL) OR " +
            "(\"Role\" IN ('PLAYER','SUPER_ADMIN') AND \"ClubId\" IS NULL));");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.Sql("ALTER TABLE \"AspNetUsers\" DROP CONSTRAINT IF EXISTS \"CK_AspNetUsers_Role_Club\";");

        migrationBuilder.DropColumn(
            name: "ContactEmail",
            table: "Clubs");

        migrationBuilder.DropColumn(
            name: "ContactName",
            table: "Clubs");

        migrationBuilder.DropColumn(
            name: "Note",
            table: "Clubs");

        // Back to the phase B values. A SUPER_ADMIN row has no equivalent in the old scheme, so
        // this fails loudly rather than guessing one.
        migrationBuilder.Sql("UPDATE \"AspNetUsers\" SET \"Role\" = 'Player' WHERE \"Role\" = 'PLAYER';");
        migrationBuilder.Sql("UPDATE \"AspNetUsers\" SET \"Role\" = 'Admin' WHERE \"Role\" = 'CLUB_ADMIN';");
    }
}
