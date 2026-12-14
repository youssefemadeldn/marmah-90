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

// The marketplace: active clubs only, a club's own slots, and a booking that says which club it
// is with.
[Collection(ApiShapeCollection.Name)]
public class MarketplaceTests : IClassFixture<ApiShapeHost>
{
    private readonly ApiShapeHost _host;

    public MarketplaceTests(ApiShapeHost host)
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

    private Guid AddClub(ClubStatus status)
    {
        using var scope = _host.Services.CreateScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var club = new Club
        {
            Id = Guid.NewGuid(), Name = $"Club {status}", Status = status,
            CreatedAt = DateTime.UtcNow, UpdatedAt = DateTime.UtcNow,
        };
        db.Clubs.Add(club);
        db.SaveChanges();
        return club.Id;
    }

    [Fact]
    public async Task The_marketplace_lists_active_clubs_only()
    {
        var pending = AddClub(ClubStatus.PENDING);
        var inactive = AddClub(ClubStatus.INACTIVE);
        using var client = ClientWith(_host.PlayerToken);

        using var response = await client.GetAsync("/api/v1/clubs");
        var raw = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.OK, raw);
        using var body = JsonDocument.Parse(raw);
        var ids = body.RootElement.GetProperty("data").EnumerateArray()
            .Select(c => c.GetProperty("id").GetString()).ToList();

        ids.Should().Contain(_host.ClubIdForTests.ToString());
        ids.Should().NotContain(pending.ToString());
        ids.Should().NotContain(inactive.ToString());
    }

    [Fact]
    public async Task A_club_that_is_not_active_answers_not_found()
    {
        var pending = AddClub(ClubStatus.PENDING);
        using var client = ClientWith(_host.PlayerToken);
        (await client.GetAsync($"/api/v1/clubs/{pending}")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await client.GetAsync($"/api/v1/clubs/{pending}/slots?date={ApiShapeHost.TodayDate:yyyy-MM-dd}"))
            .StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    [Fact]
    public async Task A_club_serves_its_own_slots()
    {
        using var client = ClientWith(_host.PlayerToken);
        using var response = await client.GetAsync(
            $"/api/v1/clubs/{_host.ClubIdForTests}/slots?date={ApiShapeHost.TodayDate:yyyy-MM-dd}");
        var raw = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.OK, raw);
        using var body = JsonDocument.Parse(raw);
        body.RootElement.GetProperty("data").GetArrayLength().Should().BeGreaterThan(0);
    }

    [Fact]
    public async Task A_booking_says_which_club_it_is_with()
    {
        Guid slotId;
        string clubName;
        using (var scope = _host.Services.CreateScope())
        {
            scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
            var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
            var slot = await db.Slots.Where(s => s.ClubId == _host.ClubIdForTests && s.StartsAt > DateTime.UtcNow)
                .OrderBy(s => s.StartsAt).FirstAsync();
            slotId = slot.Id;
            clubName = (await db.Clubs.SingleAsync(c => c.Id == _host.ClubIdForTests)).Name;
        }
        using var client = ClientWith(_host.PlayerToken);
        using var hold = await client.PostAsJsonAsync("/api/v1/bookings", new { slotId });
        var holdBody = await hold.Content.ReadAsStringAsync();
        hold.StatusCode.Should().Be(HttpStatusCode.Created, holdBody);

        using var parsed = JsonDocument.Parse(holdBody);
        var data = parsed.RootElement.GetProperty("data");
        data.GetProperty("clubName").GetString().Should().Be(clubName);
    }
}
