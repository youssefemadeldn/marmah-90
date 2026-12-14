using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using FluentAssertions;
using Marmah90.WebAPI.Tests.Common;

namespace Marmah90.WebAPI.Tests.Unit;

// /admin/club is the first endpoint phase C adds. It reads and writes the request club, which
// comes from the token, and it deliberately cannot reach anything platform-owned.
[Collection(ApiShapeCollection.Name)]
public class AdminClubTests : IClassFixture<ApiShapeHost>
{
    private readonly ApiShapeHost _host;

    public AdminClubTests(ApiShapeHost host)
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

    [Fact]
    public async Task A_club_admin_reads_its_own_club()
    {
        using var client = ClientWith(_host.AdminToken);
        using var response = await client.GetAsync("/api/v1/admin/club");

        var raw = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.OK, raw);
        using var body = JsonDocument.Parse(raw);
        body.RootElement.GetProperty("data").GetProperty("id").GetString()
            .Should().Be(_host.ClubIdForTests.ToString(), raw);
    }

    [Fact]
    public async Task A_club_admin_edits_its_display_fields_and_cannot_touch_status()
    {
        using var client = ClientWith(_host.AdminToken);
        using var update = await client.PutAsJsonAsync("/api/v1/admin/club", new
        {
            name = "Kafr El Regalt Club (renamed)",
            city = "Cairo",
            status = "INACTIVE",          // not on the DTO: must be ignored, not honoured
            commissionRate = 0.5m,        // same
        });
        update.StatusCode.Should().Be(HttpStatusCode.OK);

        using var read = await client.GetAsync("/api/v1/admin/club");
        using var body = JsonDocument.Parse(await read.Content.ReadAsStringAsync());
        var data = body.RootElement.GetProperty("data");
        data.GetProperty("name").GetString().Should().Be("Kafr El Regalt Club (renamed)");
        data.GetProperty("city").GetString().Should().Be("Cairo");
        data.GetProperty("status").GetString().Should().Be("ACTIVE");
    }

    [Fact]
    public async Task A_player_cannot_read_or_write_a_club_profile()
    {
        using var client = ClientWith(_host.PlayerToken);
        (await client.GetAsync("/api/v1/admin/club")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await client.PutAsJsonAsync("/api/v1/admin/club", new { name = "nope" })).StatusCode
            .Should().Be(HttpStatusCode.Forbidden);
    }
}
