using System.IdentityModel.Tokens.Jwt;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text;
using System.Text.Json;
using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Services.Services.AuthService.Dtos;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.IdentityModel.Tokens;

namespace Marmah90.WebAPI.Tests.Unit;

/// <summary>
/// The super-admin surface end to end: create a club, approve a pending request, provision its
/// first admin, and sign in as that admin to see the club claim point at the new club.
/// </summary>
[Collection(ApiShapeCollection.Name)]
public class SuperAdminTests : IClassFixture<ApiShapeHost>
{
    private readonly ApiShapeHost _host;

    public SuperAdminTests(ApiShapeHost host)
    {
        _host = host;
        _ = _host.CreateClient();
        _host.Seed();
    }

    private HttpClient ClientWith(string token)
    {
        var client = _host.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return client;
    }

    private static string SuperAdminToken()
    {
        var claims = new List<Claim>
        {
            new(JwtRegisteredClaimNames.Sub, Guid.NewGuid().ToString()),
            new(ClaimTypes.NameIdentifier, Guid.NewGuid().ToString()),
            new(ClaimTypes.Role, "SUPER_ADMIN"),
        };
        var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes("api-shape-key-api-shape-key-123456"));
        var token = new JwtSecurityToken("Marmah90", "Marmah90.Clients", claims,
            notBefore: DateTime.UtcNow.AddMinutes(-1), expires: DateTime.UtcNow.AddMinutes(10),
            signingCredentials: new SigningCredentials(key, SecurityAlgorithms.HmacSha256));
        return new JwtSecurityTokenHandler().WriteToken(token);
    }

    private Guid AddPendingClub(string name)
    {
        using var scope = _host.Services.CreateScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var club = new Club
        {
            Id = Guid.NewGuid(), Name = name, City = "Cairo", ContactName = "Applicant",
            ContactEmail = "applicant@example.test", Status = ClubStatus.PENDING,
            CreatedAt = DateTime.UtcNow, UpdatedAt = DateTime.UtcNow,
        };
        db.Clubs.Add(club);
        db.SaveChanges();
        return club.Id;
    }

    /// <summary>A club with a cover, made straight in the database: this test is about the takedown, not
    /// about how a picture got there.</summary>
    private (Guid ClubId, Guid AssetId) AddClubWithCover(string name)
    {
        using var scope = _host.Services.CreateScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var clubId = Guid.NewGuid();
        db.Clubs.Add(new Club
        {
            Id = clubId, Name = name, City = "Cairo", ContactName = "Owner",
            ContactEmail = "owner@example.test", Status = ClubStatus.ACTIVE,
            CoverUrl = "https://pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev/clubs/cover-test.webp",
            CreatedAt = DateTime.UtcNow, UpdatedAt = DateTime.UtcNow,
        });
        var asset = new MediaAsset
        {
            Id = Guid.NewGuid(),
            OwnerType = MediaOwnerType.Club,
            OwnerId = clubId,
            ClubId = clubId,
            Surface = MediaSurface.ClubCover,
            Key = $"clubs/{clubId:N}-cover-test.webp",
            ContentType = "image/webp",
            Bytes = 1234,
            Status = MediaStatus.Active,
            CreatedByUserId = Guid.NewGuid(),
            CreatedAt = DateTime.UtcNow,
        };
        db.MediaAssets.Add(asset);
        db.SaveChanges();
        return (clubId, asset.Id);
    }

    [Fact]
    public async Task A_super_admin_takes_a_cover_down_and_the_club_stops_pointing_at_it()
    {
        var (clubId, assetId) = AddClubWithCover("Covered Club");
        using var client = ClientWith(SuperAdminToken());

        using var listed = await client.GetAsync($"/api/v1/super-admin/clubs/{clubId}/media");
        listed.StatusCode.Should().Be(HttpStatusCode.OK);
        var media = JsonDocument.Parse(await listed.Content.ReadAsStringAsync());
        media.RootElement.GetProperty("data").EnumerateArray()
            .Should().Contain(e => e.GetProperty("id").GetGuid() == assetId);

        using var removed = await client.DeleteAsync($"/api/v1/super-admin/clubs/{clubId}/media/{assetId}");
        removed.StatusCode.Should().Be(HttpStatusCode.OK);

        using var scope = _host.Services.CreateScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        db.Clubs.Single(c => c.Id == clubId).CoverUrl.Should().BeNull("the pointer is what the apps draw from");
        var asset = db.MediaAssets.Single(a => a.Id == assetId);
        asset.Status.Should().Be(MediaStatus.Removed);
        asset.RemovedAt.Should().NotBeNull();
        db.AuditLogs.Any(a => a.Action == "club.media.takedown" && a.ClubId == clubId).Should().BeTrue();

        // The object is not deleted here: the grace period owns that.
        asset.Key.Should().Be($"clubs/{clubId:N}-cover-test.webp");
    }

    [Fact]
    public async Task Taking_the_same_picture_down_twice_is_refused_and_another_clubs_picture_is_not_found()
    {
        var (clubId, assetId) = AddClubWithCover("Twice Club");
        var (_, otherAssetId) = AddClubWithCover("Other Club");
        using var client = ClientWith(SuperAdminToken());

        (await client.DeleteAsync($"/api/v1/super-admin/clubs/{clubId}/media/{assetId}"))
            .StatusCode.Should().Be(HttpStatusCode.OK);
        (await client.DeleteAsync($"/api/v1/super-admin/clubs/{clubId}/media/{assetId}"))
            .StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await client.DeleteAsync($"/api/v1/super-admin/clubs/{clubId}/media/{otherAssetId}"))
            .StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    /// <summary>Two logos on one club and the club points at the second. The list has to say which one is
    /// in use, and Status cannot answer it: a replaced picture keeps its row and stays Active, which is
    /// what three logo uploads on the staging club left behind (run 49897091154).</summary>
    [Fact]
    public async Task The_pictures_list_names_the_logo_the_club_points_at_as_the_one_in_use()
    {
        var clubId = Guid.NewGuid();
        var olderId = Guid.NewGuid();
        var newerId = Guid.NewGuid();
        const string olderKey = "clubs/logo-older.webp";
        const string newerKey = "clubs/logo-newer.webp";

        using (var scope = _host.Services.CreateScope())
        {
            scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
            var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
            db.Clubs.Add(new Club
            {
                Id = clubId, Name = "Two Logos Club", City = "Cairo", ContactName = "Owner",
                ContactEmail = "owner@example.test", Status = ClubStatus.ACTIVE,
                // The pointer holds the newer picture while both rows are Active. The public base is the
                // one staging runs, not the one this test resolves with: the check is on the key at the end.
                LogoUrl = "https://pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev/" + newerKey,
                CreatedAt = DateTime.UtcNow, UpdatedAt = DateTime.UtcNow,
            });
            db.MediaAssets.AddRange(
                new MediaAsset
                {
                    Id = olderId, OwnerType = MediaOwnerType.Club, OwnerId = clubId, ClubId = clubId,
                    Surface = MediaSurface.ClubLogo, Key = olderKey, ContentType = "image/webp", Bytes = 1000,
                    Status = MediaStatus.Active, CreatedByUserId = Guid.NewGuid(),
                    CreatedAt = DateTime.UtcNow.AddMinutes(-5),
                },
                new MediaAsset
                {
                    Id = newerId, OwnerType = MediaOwnerType.Club, OwnerId = clubId, ClubId = clubId,
                    Surface = MediaSurface.ClubLogo, Key = newerKey, ContentType = "image/webp", Bytes = 1000,
                    Status = MediaStatus.Active, CreatedByUserId = Guid.NewGuid(), CreatedAt = DateTime.UtcNow,
                });
            db.SaveChanges();
        }

        using var client = ClientWith(SuperAdminToken());
        using var listed = await client.GetAsync($"/api/v1/super-admin/clubs/{clubId}/media");
        listed.StatusCode.Should().Be(HttpStatusCode.OK);
        var media = JsonDocument.Parse(await listed.Content.ReadAsStringAsync());
        var logos = media.RootElement.GetProperty("data").EnumerateArray()
            .Where(e => e.GetProperty("surface").GetString() == "ClubLogo")
            .ToList();

        logos.Should().HaveCount(2, "a row is the record of what a picture replaced, so both are kept");
        var inUse = logos.Where(e => e.GetProperty("inUse").GetBoolean())
            .Select(e => e.GetProperty("id").GetGuid())
            .ToList();
        inUse.Should().ContainSingle("the club draws one logo");
        inUse[0].Should().Be(newerId, "the club points at the newer picture, and the pointer is the answer");
        logos.Single(e => e.GetProperty("id").GetGuid() == olderId)
            .GetProperty("status").GetString().Should().Be("Active",
                "a replaced picture is not taken down, so its status does not change");
    }

    [Fact]
    public async Task A_super_admin_creates_a_club_and_it_appears_in_the_list()
    {
        using var client = ClientWith(SuperAdminToken());
        using var created = await client.PostAsJsonAsync("/api/v1/super-admin/clubs",
            new { name = "Second Club", city = "Giza", contactPhone = "01000000000", status = "ACTIVE" });
        var raw = await created.Content.ReadAsStringAsync();
        created.StatusCode.Should().Be(HttpStatusCode.Created, raw);

        using var list = await client.GetAsync("/api/v1/super-admin/clubs");
        using var body = JsonDocument.Parse(await list.Content.ReadAsStringAsync());
        body.RootElement.GetProperty("data").EnumerateArray()
            .Select(c => c.GetProperty("name").GetString())
            .Should().Contain("Second Club");
    }

    [Fact]
    public async Task Approving_a_request_activates_it_and_provisioning_an_admin_gives_that_admin_its_club()
    {
        var clubId = AddPendingClub("Requested Club");
        using var client = ClientWith(SuperAdminToken());

        using var approved = await client.PostAsync($"/api/v1/super-admin/club-requests/{clubId}/approve", null);
        approved.StatusCode.Should().Be(HttpStatusCode.OK, await approved.Content.ReadAsStringAsync());

        var email = $"admin-{Guid.NewGuid():N}@example.test";
        using var provisioned = await client.PostAsJsonAsync("/api/v1/super-admin/club-admins",
            new { clubId, fullName = "New Admin", email, phone = "01011112222" });
        var provisionedBody = await provisioned.Content.ReadAsStringAsync();
        provisioned.StatusCode.Should().Be(HttpStatusCode.Created, provisionedBody);

        // The password travels by email only, so the test reads it from the fake sender.
        var sent = _host.Email.TemporaryPasswords.Single(p => p.Email == email);

        using var login = _host.CreateClient();
        using var response = await login.PostAsJsonAsync("/api/v1/auth/login",
            new LoginDto { Email = email, Password = sent.Password });
        var loginBody = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.OK, loginBody);

        using var parsed = JsonDocument.Parse(loginBody);
        var data = parsed.RootElement.GetProperty("data");
        data.GetProperty("club").GetProperty("id").GetString().Should().Be(clubId.ToString());

        var token = new JwtSecurityTokenHandler().ReadJwtToken(data.GetProperty("accessToken").GetString());
        token.Claims.Single(c => c.Type == "club_id").Value.Should().Be(clubId.ToString());
        token.Claims.Single(c => c.Type == ClaimTypes.Role).Value.Should().Be("CLUB_ADMIN");

        // Every write above is in the audit log.
        using var scope = _host.Services.CreateScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var actions = await db.AuditLogs.Where(a => a.ClubId == clubId).Select(a => a.Action).ToListAsync();
        actions.Should().Contain("club-request.approve").And.Contain("club-admin.create");
    }

    [Fact]
    public async Task Rejecting_a_request_keeps_the_applicants_words_and_records_the_reason()
    {
        var clubId = AddPendingClub("Refused Club");
        using (var scope = _host.Services.CreateScope())
        {
            scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
            var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
            var club = await db.Clubs.SingleAsync(c => c.Id == clubId);
            club.Note = "We open at six and have two courts";
            await db.SaveChangesAsync();
        }

        using var client = ClientWith(SuperAdminToken());
        using var rejected = await client.PostAsJsonAsync(
            $"/api/v1/super-admin/club-requests/{clubId}/reject",
            new { reason = "The address is outside the city we cover" });
        rejected.StatusCode.Should().Be(HttpStatusCode.OK, await rejected.Content.ReadAsStringAsync());

        using var check = _host.Services.CreateScope();
        check.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var after = check.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var refused = await after.Clubs.SingleAsync(c => c.Id == clubId);
        refused.Status.Should().Be(ClubStatus.INACTIVE);
        refused.Note.Should().Be("We open at six and have two courts");

        var audit = await after.AuditLogs.SingleAsync(a => a.ClubId == clubId && a.Action == "club-request.reject");
        audit.Payload.Should().Contain("The address is outside the city we cover");
    }

    [Fact]
    public async Task A_request_cannot_be_refused_without_a_reason()
    {
        var clubId = AddPendingClub("No Reason Club");
        using var client = ClientWith(SuperAdminToken());
        using var rejected = await client.PostAsJsonAsync(
            $"/api/v1/super-admin/club-requests/{clubId}/reject", new { reason = "   " });
        rejected.StatusCode.Should().Be(HttpStatusCode.UnprocessableEntity, await rejected.Content.ReadAsStringAsync());
    }

    [Fact]
    public async Task A_club_admin_cannot_reach_the_super_admin_surface()
    {
        using var client = ClientWith(_host.AdminToken);
        (await client.GetAsync("/api/v1/super-admin/clubs")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await client.PostAsJsonAsync("/api/v1/super-admin/clubs", new { name = "Nope" })).StatusCode
            .Should().Be(HttpStatusCode.Forbidden);
    }
}
