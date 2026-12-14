using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Enums;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.AuthService;
using Marmah90.Services.Services.AuthService.Dtos;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

public class AuthFlowTests : IAsyncLifetime
{
    private readonly TestHost _host = new();

    public Task InitializeAsync() => Task.CompletedTask;
    public async Task DisposeAsync() => await _host.DisposeAsync();

    private Task<ServiceResult<AuthResultDto>> Register(string email = "ali@example.test") => _host.Run(sp =>
        sp.GetRequiredService<IAuthService>().RegisterAsync(new RegisterDto
        {
            FullName = "Ali", Nickname = "Zizo", Phone = "01012345678", Email = email, Password = "Passw0rd-ok",
        }));

    [Fact]
    public async Task Register_stores_the_nickname_and_returns_it()
    {
        var registered = await Register();
        registered.Success.Should().BeTrue();
        registered.Data!.User.Nickname.Should().Be("Zizo");
    }

    [Fact]
    public async Task Register_then_login_works_and_phone_is_normalized()
    {
        var registered = await Register();
        registered.Success.Should().BeTrue();
        registered.Data!.User.Phone.Should().Be("+201012345678");

        var login = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .LoginAsync(new LoginDto { Email = "ali@example.test", Password = "Passw0rd-ok" }));
        login.Success.Should().BeTrue();
        login.Data!.AccessToken.Should().NotBeNullOrEmpty();
    }


    [Fact]
    public async Task A_club_admin_token_carries_the_club_and_the_login_payload_describes_it()
    {
        var admin = await _host.AddUserAsync("Club Admin", UserRole.CLUB_ADMIN, clubId: _host.ClubId);

        var login = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .LoginAsync(new LoginDto { Email = admin.Email!, Password = "Passw0rd-ok" }));
        login.Success.Should().BeTrue();

        var token = new System.IdentityModel.Tokens.Jwt.JwtSecurityTokenHandler()
            .ReadJwtToken(login.Data!.AccessToken);
        token.Claims.Should().ContainSingle(c => c.Type == "club_id")
            .Which.Value.Should().Be(_host.ClubId.ToString());

        var club = await _host.Run(async sp =>
            await sp.GetRequiredService<Marmah90DbContext>().Clubs.SingleAsync(c => c.Id == _host.ClubId));
        login.Data.Club.Should().NotBeNull();
        login.Data.Club!.Id.Should().Be(_host.ClubId);
        login.Data.Club.Name.Should().Be(club.Name);
    }

    [Fact]
    public async Task A_player_token_carries_no_club_and_the_payload_has_none()
    {
        await Register();
        var login = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .LoginAsync(new LoginDto { Email = "ali@example.test", Password = "Passw0rd-ok" }));
        login.Success.Should().BeTrue();

        var token = new System.IdentityModel.Tokens.Jwt.JwtSecurityTokenHandler()
            .ReadJwtToken(login.Data!.AccessToken);
        token.Claims.Should().NotContain(c => c.Type == "club_id");
        login.Data.Club.Should().BeNull();
    }

    [Fact]
    public async Task Duplicate_email_is_a_conflict()
    {
        await Register();
        (await Register()).ErrorCode.Should().Be(ErrorCodes.EmailExists);
    }

    [Fact]
    public async Task Wrong_password_and_unknown_email_share_one_code()
    {
        await Register();
        var wrong = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .LoginAsync(new LoginDto { Email = "ali@example.test", Password = "nope-nope-nope" }));
        var unknown = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .LoginAsync(new LoginDto { Email = "who@example.test", Password = "nope-nope-nope" }));

        wrong.ErrorCode.Should().Be(ErrorCodes.InvalidCredentials);
        unknown.ErrorCode.Should().Be(ErrorCodes.InvalidCredentials);
    }

    [Fact]
    public async Task Five_failed_logins_lock_the_account()
    {
        await Register();
        for (var i = 0; i < 5; i++)
            await _host.Run(sp => sp.GetRequiredService<IAuthService>()
                .LoginAsync(new LoginDto { Email = "ali@example.test", Password = "wrong-wrong" }));

        var locked = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .LoginAsync(new LoginDto { Email = "ali@example.test", Password = "Passw0rd-ok" }));
        locked.ErrorCode.Should().Be(ErrorCodes.AccountLocked);
    }

    [Fact]
    public async Task Refresh_rotates_the_token_and_the_old_one_stops_working()
    {
        var registered = await Register();
        var first = registered.Data!.RefreshToken;

        var rotated = await _host.Run(sp => sp.GetRequiredService<IAuthService>().RefreshAsync(new RefreshDto { RefreshToken = first }));
        rotated.Success.Should().BeTrue();
        rotated.Data!.RefreshToken.Should().NotBe(first);

        var reuse = await _host.Run(sp => sp.GetRequiredService<IAuthService>().RefreshAsync(new RefreshDto { RefreshToken = first }));
        reuse.ErrorCode.Should().Be(ErrorCodes.InvalidRefreshToken);
    }

    [Fact]
    public async Task Forgot_password_replies_the_same_for_unknown_emails_and_sends_nothing()
    {
        var result = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .ForgotPasswordAsync(new ForgotPasswordDto { Email = "ghost@example.test" }));

        result.Success.Should().BeTrue();
        _host.Email.Sent.Should().BeEmpty();
    }

    [Fact]
    public async Task Password_reset_link_works_once_and_expires_after_an_hour()
    {
        var registered = await Register();
        await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .ForgotPasswordAsync(new ForgotPasswordDto { Email = "ali@example.test" }));

        var link = _host.Email.Sent.Single().Link;
        var token = Uri.UnescapeDataString(link[(link.IndexOf("token=", StringComparison.Ordinal) + 6)..]);

        var reset = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .ResetPasswordAsync(new ResetPasswordDto { Token = token, NewPassword = "Brand-new-pass1" }));
        reset.Success.Should().BeTrue();

        var again = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .ResetPasswordAsync(new ResetPasswordDto { Token = token, NewPassword = "Another-pass-2" }));
        again.ErrorCode.Should().Be(ErrorCodes.InvalidResetToken);

        (await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .LoginAsync(new LoginDto { Email = "ali@example.test", Password = "Brand-new-pass1" }))).Success.Should().BeTrue();

        // Old sessions were revoked by the reset.
        var oldSession = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .RefreshAsync(new RefreshDto { RefreshToken = registered.Data!.RefreshToken }));
        oldSession.ErrorCode.Should().Be(ErrorCodes.InvalidRefreshToken);
    }

    [Fact]
    public async Task Expired_reset_link_is_rejected()
    {
        await Register();
        await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .ForgotPasswordAsync(new ForgotPasswordDto { Email = "ali@example.test" }));
        var link = _host.Email.Sent.Single().Link;
        var token = Uri.UnescapeDataString(link[(link.IndexOf("token=", StringComparison.Ordinal) + 6)..]);

        _host.Clock.Advance(TimeSpan.FromMinutes(61));
        var reset = await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .ResetPasswordAsync(new ResetPasswordDto { Token = token, NewPassword = "Brand-new-pass1" }));
        reset.ErrorCode.Should().Be(ErrorCodes.InvalidResetToken);
    }

    [Fact]
    public async Task Reset_token_is_stored_hashed()
    {
        await Register();
        await _host.Run(sp => sp.GetRequiredService<IAuthService>()
            .ForgotPasswordAsync(new ForgotPasswordDto { Email = "ali@example.test" }));
        var link = _host.Email.Sent.Single().Link;
        var token = Uri.UnescapeDataString(link[(link.IndexOf("token=", StringComparison.Ordinal) + 6)..]);

        using var scope = _host.Scope();
        var stored = await scope.ServiceProvider.GetRequiredService<Marmah90DbContext>().PasswordResetTokens.SingleAsync();
        stored.TokenHash.Should().NotBe(token);
    }
}
