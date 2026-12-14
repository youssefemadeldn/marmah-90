using System.IdentityModel.Tokens.Jwt;
using System.Net;
using System.Net.Http.Headers;
using System.Security.Claims;
using System.Text;
using FluentAssertions;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.IdentityModel.Tokens;

namespace Marmah90.WebAPI.Tests.Unit;

/// <summary>
/// The two policies phase C introduces, driven through the real pipeline. The point of these is
/// the failing cases: a club admin without a club claim must be refused rather than treated as
/// "no club to scope to", and a player must not reach either surface.
/// </summary>
[Collection(ApiShapeCollection.Name)]
public class PolicyTests : IClassFixture<ApiShapeHost>
{
    private readonly ApiShapeHost _host;

    // One host, and therefore one seeded database, for the whole class: a second seed into the
    // same database would collide on the slot's (pitch, start) unique index.
    public PolicyTests(ApiShapeHost host)
    {
        _host = host;
        _ = _host.CreateClient();
        _host.Seed();
    }

    private async Task<HttpStatusCode> StatusAsync(string path, string token)
    {
        using var client = _host.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        using var response = await client.GetAsync(path);
        return response.StatusCode;
    }

    // Signed with the test host's own key, so the pipeline validates it like any other token.
    private static string TokenFor(string role, Guid? clubId)
    {
        var claims = new List<Claim>
        {
            new(JwtRegisteredClaimNames.Sub, Guid.NewGuid().ToString()),
            new(ClaimTypes.NameIdentifier, Guid.NewGuid().ToString()),
            new(ClaimTypes.Role, role),
        };
        if (clubId is { } id) claims.Add(new("club_id", id.ToString()));

        // The ApiShapeHost's own settings, which is the host these tests drive.
        var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes("api-shape-key-api-shape-key-123456"));
        var token = new JwtSecurityToken(
            "Marmah90", "Marmah90.Clients", claims,
            notBefore: DateTime.UtcNow.AddMinutes(-1), expires: DateTime.UtcNow.AddMinutes(10),
            signingCredentials: new SigningCredentials(key, SecurityAlgorithms.HmacSha256));
        return new JwtSecurityTokenHandler().WriteToken(token);
    }

    [Fact]
    public async Task A_club_admin_token_reaches_the_admin_surface()
        => (await StatusAsync("/api/v1/admin/settings", _host.AdminToken)).Should().Be(HttpStatusCode.OK);

    [Fact]
    public async Task A_player_token_is_refused_on_the_admin_surface()
        => (await StatusAsync("/api/v1/admin/settings", _host.PlayerToken)).Should().Be(HttpStatusCode.Forbidden);

    [Fact]
    public async Task A_club_admin_without_a_club_claim_is_refused()
        => (await StatusAsync("/api/v1/admin/settings", TokenFor("CLUB_ADMIN", null)))
            .Should().Be(HttpStatusCode.Forbidden);

    [Fact]
    public async Task A_super_admin_is_refused_on_the_club_admin_surface()
        => (await StatusAsync("/api/v1/admin/settings", TokenFor("SUPER_ADMIN", null)))
            .Should().Be(HttpStatusCode.Forbidden);

    [Fact]
    public async Task A_player_token_still_reaches_the_player_surface()
        => (await StatusAsync("/api/v1/pitch", _host.PlayerToken)).Should().Be(HttpStatusCode.OK);
}
