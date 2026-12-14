using System.Security.Claims;
using FluentAssertions;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.WebAPI.Helpers;
using Marmah90.WebAPI.Middleware;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Options;

namespace Marmah90.WebAPI.Tests.Unit;

// The rule phase C introduces: the club comes from the token, not from the path. These drive the
// middleware directly, so the four modes are pinned without needing an endpoint for each.
public class TenancyMiddlewareTests
{
    private static readonly Guid LaunchClub = Guid.Parse("3f7c1a52-9b4e-4d3a-8c11-6a0b5e2d7001");

    private static async Task<IClubContext> RunAsync(ClaimsPrincipal user)
    {
        var context = new ClubContext();
        var http = new DefaultHttpContext { User = user };
        var middleware = new TenancyMiddleware(_ => Task.CompletedTask);
        await middleware.InvokeAsync(http, context, Options.Create(new TenancyOptions { LaunchClubId = LaunchClub }));
        return context;
    }

    private static ClaimsPrincipal Principal(UserRole role, Guid? clubId)
    {
        var claims = new List<Claim> { new(ClaimTypes.Role, role.ToString()) };
        if (clubId is { } id) claims.Add(new(ClaimsExtensions.ClubIdClaim, id.ToString()));
        return new ClaimsPrincipal(new ClaimsIdentity(claims, "test"));
    }

    [Fact]
    public async Task A_club_admin_is_scoped_to_its_own_club()
    {
        var club = Guid.NewGuid();
        var context = await RunAsync(Principal(UserRole.CLUB_ADMIN, club));
        context.IsCrossTenant.Should().BeFalse();
        context.ClubId.Should().Be(club);
    }

    [Fact]
    public async Task A_player_reads_across_clubs_and_keeps_the_launch_club()
    {
        var context = await RunAsync(Principal(UserRole.PLAYER, null));
        context.IsCrossTenant.Should().BeTrue();
        context.ClubId.Should().Be(LaunchClub);
    }

    [Fact]
    public async Task A_super_admin_reads_across_clubs()
    {
        var context = await RunAsync(Principal(UserRole.SUPER_ADMIN, null));
        context.IsCrossTenant.Should().BeTrue();
        context.ClubId.Should().Be(LaunchClub);
    }

    [Fact]
    public async Task An_anonymous_request_reads_across_clubs()
    {
        var context = await RunAsync(new ClaimsPrincipal(new ClaimsIdentity()));
        context.IsCrossTenant.Should().BeTrue();
        context.ClubId.Should().Be(LaunchClub);
    }

    [Fact]
    public async Task A_club_admin_role_without_the_claim_is_not_scoped_to_anything()
    {
        // Fails closed: no claim means no club, so the request is treated as cross-tenant rather
        // than silently scoped to the launch club as if it were that club's admin.
        var context = await RunAsync(Principal(UserRole.CLUB_ADMIN, null));
        context.IsCrossTenant.Should().BeTrue();
    }
}
