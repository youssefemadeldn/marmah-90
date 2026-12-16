using Marmah90.Data.Entities;
using Marmah90.Services.Services.UserService.Dtos;

namespace Marmah90.Services.Services.UserService;

public static class UserMapper
{
    public static UserDetailsDto ToDetails(AppUser u) => new()
    {
        Id = u.Id,
        FullName = u.FullName,
        Nickname = u.Nickname,
        Phone = u.PhoneNumber ?? string.Empty,
        Email = u.Email ?? string.Empty,
        Role = u.Role.ToString(),
        PreferredLanguage = u.PreferredLanguage.ToString(),
        AvatarUrl = u.AvatarUrl,
    };

    public static UserProfileDto ToProfile(AppUser u, int bookingsCount = 0) => new()
    {
        Id = u.Id,
        FullName = u.FullName,
        Nickname = u.Nickname,
        Phone = u.PhoneNumber ?? string.Empty,
        Email = u.Email ?? string.Empty,
        IsBlocked = u.IsBlocked,
        BookingsCount = bookingsCount,
        AvatarUrl = u.AvatarUrl,
    };
}
