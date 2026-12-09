using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Repository.Specifications.Paginated;

namespace Marmah90.Repository.Specifications.AnnouncementSpecifications;

public class AnnouncementWithSpecs : BaseSpecification<Announcement>
{
    public AnnouncementWithSpecs(Guid id) : base(x => x.Id == id)
    {
    }

    public AnnouncementWithSpecs(PaginationSpecification paging) : base(x => true)
    {
        ApplyOrderByDescending(x => x.CreatedAt);
        ApplyPaging(paging.Skip, paging.PageSize);
    }

    private AnnouncementWithSpecs(System.Linq.Expressions.Expression<Func<Announcement, bool>> criteria) : base(criteria)
    {
        ApplyOrderBy(x => x.ScheduledFor);
    }

    // Scheduled announcements whose time has come.
    public static AnnouncementWithSpecs Due(DateTime nowUtc)
        => new(x => x.Status == AnnouncementStatus.Scheduled && x.ScheduledFor <= nowUtc);

    // Announcements one admin created since a point in time (rate limit window). Cancelled ones do not count.
    public static AnnouncementWithSpecs CreatedBy(Guid adminId, DateTime sinceUtc)
        => new(x => x.CreatedByUserId == adminId && x.CreatedAt >= sinceUtc && x.Status != AnnouncementStatus.Cancelled);
}

public class UserNotificationWithSpecs : BaseSpecification<UserNotification>
{
    public UserNotificationWithSpecs(Guid userId, Guid id) : base(x => x.UserId == userId && x.Id == id)
    {
    }

    public UserNotificationWithSpecs(Guid userId, PaginationSpecification paging) : base(x => x.UserId == userId)
    {
        ApplyOrderByDescending(x => x.CreatedAt);
        ApplyPaging(paging.Skip, paging.PageSize);
    }

    private UserNotificationWithSpecs(Guid userId, bool unread) : base(x => x.UserId == userId && x.ReadAt == null)
    {
    }

    public static UserNotificationWithSpecs UnreadOf(Guid userId) => new(userId, true);

    // Every inbox row of one user, for account deletion.
    public UserNotificationWithSpecs(Guid userId) : base(x => x.UserId == userId)
    {
    }
}

public class AudienceWithSpecs : BaseSpecification<AppUser>
{
    private AudienceWithSpecs(System.Linq.Expressions.Expression<Func<AppUser, bool>> criteria, bool withDevices)
        : base(criteria)
    {
        if (withDevices) AddInclude(x => x.DeviceTokens);
    }

    // Active players. BookedThisWeek: with a confirmed booking starting between now and the end of the window.
    public static AudienceWithSpecs For(AnnouncementAudience audience, DateTime nowUtc, bool withDevices)
    {
        var to = nowUtc.AddDays(7);
        return audience == AnnouncementAudience.AllPlayers
            ? new(x => x.Role == UserRole.Player && !x.IsBlocked, withDevices)
            : new(x => x.Role == UserRole.Player && !x.IsBlocked
                       && x.Bookings.Any(b => b.Status == BookingStatus.Confirmed
                                              && b.Slot.StartsAt >= nowUtc && b.Slot.StartsAt < to), withDevices);
    }
}
