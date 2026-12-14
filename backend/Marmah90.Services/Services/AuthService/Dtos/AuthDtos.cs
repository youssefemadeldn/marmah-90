using Marmah90.Services.Services.UserService.Dtos;

namespace Marmah90.Services.Services.AuthService.Dtos;

public class RegisterDto
{
    public required string FullName { get; init; }
    public required string Nickname { get; init; }
    public required string Phone { get; init; }
    public required string Email { get; init; }
    public required string Password { get; init; }
    public string? PreferredLanguage { get; init; }
}

public class LoginDto
{
    public required string Email { get; init; }
    public required string Password { get; init; }
}

public class RefreshDto
{
    public required string RefreshToken { get; init; }
}

public class ForgotPasswordDto
{
    public required string Email { get; init; }
}

public class ResetPasswordDto
{
    public required string Token { get; init; }
    public required string NewPassword { get; init; }
}

public class AuthResultDto
{
    public required string AccessToken { get; init; }
    public required string RefreshToken { get; init; }
    public required UserDetailsDto User { get; init; }

    // The club a club admin answers for, so the admin app can render its own name and
    // logo without a second call. Null for a player and for a super admin.
    public ClubSummaryDto? Club { get; init; }
}

public class ClubSummaryDto
{
    public required Guid Id { get; init; }
    public required string Name { get; init; }
    public string? NameAr { get; init; }
    public string? LogoUrl { get; init; }
    public required string Status { get; init; }
}

public class TokenPairDto
{
    public required string AccessToken { get; init; }
    public required string RefreshToken { get; init; }
}
