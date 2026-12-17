using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// G-MEDIA-10 over HTTP, on the route the player app actually reads its board from. The service test
// proves the rule; this one proves the club route carries the viewer, which is the half that a
// unit test cannot show: a route that forgets to pass the caller hides nothing and looks fine.
[Collection(ApiShapeCollection.Name)]
public class MediaReportBoardTests : IClassFixture<ApiShapeHost>
{
    private readonly ApiShapeHost _host;
    private readonly AppUser _other;
    private readonly Guid _assetId;
    private readonly Guid _slotId = Guid.Parse("aaaaaaaa-0000-4000-8000-000000000001");

    public MediaReportBoardTests(ApiShapeHost host)
    {
        _host = host;
        _ = _host.CreateClient();
        _host.Seed();

        using var scope = _host.Services.CreateScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();

        // The booked player gets a photo, the way the app sets one: an asset row plus the pointer.
        var owner = db.Users.Single(u => u.Id == ApiShapeHost.PlayerId);
        _assetId = Guid.NewGuid();
        var key = $"users/{owner.Id:N}-avatar-shape.webp";
        db.MediaAssets.Add(new MediaAsset
        {
            Id = _assetId,
            OwnerType = MediaOwnerType.User,
            OwnerId = owner.Id,
            Surface = MediaSurface.UserAvatar,
            Key = key,
            ContentType = "image/webp",
            Bytes = 1024,
            CreatedByUserId = owner.Id,
            CreatedAt = DateTime.UtcNow,
        });
        owner.AvatarUrl = key;

        // A second player, who is the one doing the reporting.
        _other = new AppUser
        {
            Id = Guid.NewGuid(), UserName = "other@example.test", NormalizedUserName = "OTHER@EXAMPLE.TEST",
            Email = "other@example.test", NormalizedEmail = "OTHER@EXAMPLE.TEST", EmailConfirmed = true,
            FullName = "Other Player", PhoneNumber = "+201001112222", Role = UserRole.PLAYER,
            PreferredLanguage = AppLanguage.Ar, SecurityStamp = "shape", ConcurrencyStamp = "shape",
        };
        db.Users.Add(_other);
        db.SaveChanges();
    }

    private HttpClient ClientWith(string token)
    {
        var client = _host.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return client;
    }

    private static async Task<JsonElement> CardOn(HttpResponseMessage response, Guid slotId)
    {
        var raw = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.OK, raw);
        using var body = JsonDocument.Parse(raw);
        return body.RootElement.GetProperty("data").EnumerateArray()
            .First(s => s.GetProperty("id").GetString() == slotId.ToString()).Clone();
    }

    private static string? UrlOf(JsonElement card) =>
        card.GetProperty("bookedByAvatarUrl").ValueKind == JsonValueKind.Null
            ? null
            : card.GetProperty("bookedByAvatarUrl").GetString();

    private static string? AssetOf(JsonElement card) =>
        card.GetProperty("bookedByAvatarAssetId").ValueKind == JsonValueKind.Null
            ? null
            : card.GetProperty("bookedByAvatarAssetId").GetString();

    /// <summary>The card with the two photo fields taken out, so a comparison can say the rest did not move.</summary>
    private static string WithoutPhoto(JsonElement card)
    {
        var fields = card.EnumerateObject()
            .Where(p => p.Name is not ("bookedByAvatarUrl" or "bookedByAvatarAssetId"))
            .Select(p => $"{p.Name}={p.Value.GetRawText()}");
        return string.Join(";", fields);
    }

    [Fact]
    public async Task The_club_board_hides_a_reported_picture_from_the_reporter_only()
    {
        var path = $"/api/v1/clubs/{_host.ClubIdForTests}/slots?date={ApiShapeHost.TodayDate:yyyy-MM-dd}";

        using var before = ClientWith(_host.TokenFor(_other));
        using var beforeResponse = await before.GetAsync(path);
        var cardBefore = await CardOn(beforeResponse, _slotId);
        UrlOf(cardBefore).Should().NotBeNull();
        AssetOf(cardBefore).Should().Be(_assetId.ToString());

        using var report = ClientWith(_host.TokenFor(_other));
        using var posted = await report.PostAsJsonAsync("/api/v1/media/reports",
            new { mediaAssetId = _assetId, reason = "Inappropriate", slotId = _slotId });
        var postedBody = await posted.Content.ReadAsStringAsync();
        posted.StatusCode.Should().Be(HttpStatusCode.OK, postedBody);

        using var after = ClientWith(_host.TokenFor(_other));
        using var afterResponse = await after.GetAsync(path);
        var cardAfter = await CardOn(afterResponse, _slotId);
        UrlOf(cardAfter).Should().BeNull("the route the app reads has to carry the viewer, or nothing is hidden");
        AssetOf(cardAfter).Should().BeNull();
        // Only the picture goes: the card is otherwise the same card, status and name included.
        WithoutPhoto(cardAfter).Should().Be(WithoutPhoto(cardBefore));

        using var owner = ClientWith(_host.PlayerToken);
        using var ownerResponse = await owner.GetAsync(path);
        var cardForOwner = await CardOn(ownerResponse, _slotId);
        UrlOf(cardForOwner).Should().Be(UrlOf(cardBefore), "a report hides one picture from one person");
        AssetOf(cardForOwner).Should().Be(_assetId.ToString());

        using var legacy = ClientWith(_host.TokenFor(_other));
        using var legacyResponse = await legacy.GetAsync($"/api/v1/slots?date={ApiShapeHost.TodayDate:yyyy-MM-dd}");
        var legacyCard = await CardOn(legacyResponse, _slotId);
        UrlOf(legacyCard).Should().BeNull("the other player board route hides it too");
    }
}
