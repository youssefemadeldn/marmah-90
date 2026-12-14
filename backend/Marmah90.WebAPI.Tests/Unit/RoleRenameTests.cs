using System.IdentityModel.Tokens.Jwt;
using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Enums;
using Marmah90.Services.Services.AuthService;
using Marmah90.Services.Services.AuthService.Dtos;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// Phase C renamed the two stored roles. These are the checks that the names are the only thing
// that changed: three members, the renamed values in the database, and a token that says which.
public class RoleRenameTests : IAsyncLifetime
{
    private readonly TestHost _host = new();

    public Task InitializeAsync() => Task.CompletedTask;
    public async Task DisposeAsync() => await _host.DisposeAsync();

    [Fact]
    public void The_role_enum_has_exactly_three_members()
    {
        Enum.GetNames<UserRole>().Should().BeEquivalentTo(["PLAYER", "CLUB_ADMIN", "SUPER_ADMIN"]);
        Enum.GetNames<UserRole>().Should().NotContain("Admin").And.NotContain("Player");
    }

    [Fact]
    public async Task The_stored_roles_are_the_renamed_values()
    {
        await _host.AddUserAsync("A Player", UserRole.PLAYER);
        await _host.AddUserAsync("An Admin", UserRole.CLUB_ADMIN, clubId: _host.ClubId);

        await using var scope = _host.Root.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var stored = await db.Users.Select(u => u.Role.ToString()).Distinct().ToListAsync();

        stored.Should().BeEquivalentTo(["PLAYER", "CLUB_ADMIN"]);
        stored.Should().NotContain("Admin").And.NotContain("Player");
    }

    [Fact]
    public async Task A_login_issues_the_renamed_role()
    {
        var admin = await _host.AddUserAsync("Club Admin", UserRole.CLUB_ADMIN, clubId: _host.ClubId);
        var login = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .LoginAsync(new LoginDto { Email = admin.Email!, Password = "Passw0rd-ok" }));

        login.Success.Should().BeTrue();
        login.Data!.User.Role.Should().Be(nameof(UserRole.CLUB_ADMIN));
        var token = new JwtSecurityTokenHandler().ReadJwtToken(login.Data.AccessToken);
        token.Claims.Where(c => c.Type is "role" or System.Security.Claims.ClaimTypes.Role)
            .Should().ContainSingle().Which.Value.Should().Be("CLUB_ADMIN");
    }
}
