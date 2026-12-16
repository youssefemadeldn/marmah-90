namespace Marmah90.Services.Services.UserService.Dtos;

public class UserDetailsDto
{
    public required Guid Id { get; init; }
    public required string FullName { get; init; }
    public string? Nickname { get; init; }
    public required string Phone { get; init; }
    public required string Email { get; init; }
    public required string Role { get; init; }
    public required string PreferredLanguage { get; init; }
    public string? AvatarUrl { get; init; }
}

public class UserProfileDto
{
    public required Guid Id { get; init; }
    public required string FullName { get; init; }
    public string? Nickname { get; init; }
    public required string Phone { get; init; }
    public required string Email { get; init; }
    public required bool IsBlocked { get; init; }
    public int BookingsCount { get; init; }
    public string? AvatarUrl { get; init; }
}

public class UpdateProfileDto
{
    public required string FullName { get; init; }
    public required string Phone { get; init; }
    public string? Nickname { get; init; }
    public required string PreferredLanguage { get; init; }
}

public class BlockUserDto
{
    public required bool IsBlocked { get; init; }
}
