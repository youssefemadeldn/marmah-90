using System.ComponentModel.DataAnnotations;
using Marmah90.Data.Enums;

namespace Marmah90.Data.Entities;

public class Announcement
{
    public Guid Id { get; set; }

    /// <summary>The club whose players this announcement reaches. Nullable until M3.</summary>
    public Guid? ClubId { get; set; }

    // English text. Empty when the admin wrote Arabic only.
    [MaxLength(120)]
    public string Title { get; set; } = string.Empty;

    [MaxLength(1000)]
    public string Body { get; set; } = string.Empty;

    // Arabic text. Empty when the admin wrote English only. At least one language is complete.
    [MaxLength(120)]
    public string TitleAr { get; set; } = string.Empty;

    [MaxLength(1000)]
    public string BodyAr { get; set; } = string.Empty;

    public AnnouncementType Type { get; set; }
    public AnnouncementAudience Audience { get; set; }
    public AnnouncementStatus Status { get; set; } = AnnouncementStatus.Scheduled;

    // Immediate sends use the creation time. The dispatch job picks up due rows.
    public DateTime ScheduledFor { get; set; }
    public DateTime? SentAt { get; set; }
    public Guid CreatedByUserId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public int RecipientCount { get; set; }
    public int DeliveredCount { get; set; }
    public int FailedCount { get; set; }
}

// One inbox row per player per announcement.
public class UserNotification
{
    public Guid Id { get; set; }
    public Guid UserId { get; set; }
    public Guid AnnouncementId { get; set; }
    public AnnouncementType Type { get; set; }

    [MaxLength(120)]
    public string Title { get; set; } = string.Empty;

    [MaxLength(1000)]
    public string Body { get; set; } = string.Empty;

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? ReadAt { get; set; }
}
