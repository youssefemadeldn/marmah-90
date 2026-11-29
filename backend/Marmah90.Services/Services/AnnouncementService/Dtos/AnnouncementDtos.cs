namespace Marmah90.Services.Services.AnnouncementService.Dtos;

public class CreateAnnouncementDto
{
    // English and Arabic. At least one language needs both title and message.
    public string Title { get; init; } = string.Empty;
    public string Body { get; init; } = string.Empty;
    public string TitleAr { get; init; } = string.Empty;
    public string BodyAr { get; init; } = string.Empty;
    public required string Type { get; init; }
    public required string Audience { get; init; }

    // UTC. Null means send now.
    public DateTime? ScheduledFor { get; init; }
}

public class AudiencePreviewRequestDto
{
    public required string Audience { get; init; }
}

public class AudiencePreviewDto
{
    public required int Recipients { get; init; }
    public required int Devices { get; init; }
}

public class AnnouncementDto
{
    public required Guid Id { get; init; }
    public required string Title { get; init; }
    public required string Body { get; init; }
    public required string TitleAr { get; init; }
    public required string BodyAr { get; init; }
    public required string Type { get; init; }
    public required string Audience { get; init; }
    public required string Status { get; init; }
    public required DateTime ScheduledFor { get; init; }
    public DateTime? SentAt { get; init; }
    public required DateTime CreatedAt { get; init; }
    public required int RecipientCount { get; init; }
    public required int DeliveredCount { get; init; }
    public required int FailedCount { get; init; }

}

public class NotificationDto
{
    public required Guid Id { get; init; }
    public required string Type { get; init; }
    public required string Title { get; init; }
    public required string Body { get; init; }
    public required DateTime CreatedAt { get; init; }
    public required bool IsRead { get; init; }

}

public class NotificationSettingsDto
{
    public required bool Announcements { get; init; }
    public required bool Offers { get; init; }
    public required bool ScheduleChanges { get; init; }
}

public class PushTestResultDto
{
    public required int Devices { get; init; }
    public required int Delivered { get; init; }
    public required int Failed { get; init; }
}

public class UnreadCountDto
{
    public required int Unread { get; init; }
}
