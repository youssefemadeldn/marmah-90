using Marmah90.Data.Enums;
using Microsoft.AspNetCore.Identity;

namespace Marmah90.Data.Entities;

public class AppUser : IdentityUser<Guid>
{
    public string FullName { get; set; } = string.Empty;
    public UserRole Role { get; set; } = UserRole.Player;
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
