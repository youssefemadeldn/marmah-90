using System.ComponentModel.DataAnnotations;
using Marmah90.Data.Enums;
using Microsoft.AspNetCore.Identity;

namespace Marmah90.Data.Entities;

public class AppUser : IdentityUser<Guid>
{
    public string FullName { get; set; } = string.Empty;

    // Display-only name shown on slots the player books. Never unique, 3-20 chars, nullable for existing users.
    [MaxLength(20)]
    public string? Nickname { get; set; }
    public UserRole Role { get; set; } = UserRole.PLAYER;

    /// <summary>
    /// The club an admin belongs to. Null for players and for a super admin. The role and club
    /// check constraint arrives in phase C with the role rename, because the roles are still
    /// Admin and Player at the end of phase B.
    /// </summary>
    public Guid? ClubId { get; set; }
    /// <summary>The photo the account holder set for themselves. Null means draw initials.</summary>
    public string? AvatarUrl { get; set; }

    public bool IsBlocked { get; set; }
    public AppLanguage PreferredLanguage { get; set; } = AppLanguage.Ar;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    // Push opt-ins per announcement type. The inbox always keeps the message.
    public bool NotifyAnnouncements { get; set; } = true;
    public bool NotifyOffers { get; set; } = true;
    public bool NotifyScheduleChanges { get; set; } = true;

    public ICollection<Booking> Bookings { get; set; } = [];
    public ICollection<RefreshToken> RefreshTokens { get; set; } = [];
    public ICollection<DeviceToken> DeviceTokens { get; set; } = [];
}
