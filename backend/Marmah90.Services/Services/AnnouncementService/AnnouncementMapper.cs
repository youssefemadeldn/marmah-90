using Marmah90.Data.Entities;
using Marmah90.Services.Services.AnnouncementService.Dtos;

namespace Marmah90.Services.Services.AnnouncementService;

public static class AnnouncementMapper
{
    public static AnnouncementDto ToDto(Announcement a) => new()
    {
        Id = a.Id, Title = a.Title, Body = a.Body, TitleAr = a.TitleAr, BodyAr = a.BodyAr,
        Type = a.Type.ToString(), Audience = a.Audience.ToString(), Status = a.Status.ToString(),
        ScheduledFor = a.ScheduledFor, SentAt = a.SentAt, CreatedAt = a.CreatedAt,
        RecipientCount = a.RecipientCount, DeliveredCount = a.DeliveredCount, FailedCount = a.FailedCount,
    };

    public static NotificationDto ToDto(UserNotification n) => new()
    {
        Id = n.Id, Type = n.Type.ToString(), Title = n.Title, Body = n.Body, CreatedAt = n.CreatedAt, IsRead = n.ReadAt != null,
    };

    // The player's language first. Falls back to the other language when theirs is not complete.
    public static (string Title, string Body) Resolve(Announcement a, bool arabic)
    {
        var hasAr = a.TitleAr.Length > 0 && a.BodyAr.Length > 0;
        var hasEn = a.Title.Length > 0 && a.Body.Length > 0;
        if (arabic) return hasAr || !hasEn ? (a.TitleAr, a.BodyAr) : (a.Title, a.Body);
        return hasEn || !hasAr ? (a.Title, a.Body) : (a.TitleAr, a.BodyAr);
    }
}
