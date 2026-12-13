using System.Linq.Expressions;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Repository.Specifications.Paginated;

namespace Marmah90.Repository.Specifications.BookingSpecifications;

public class BookingWithSpecs : BaseSpecification<Booking>
{
    // Player: one booking by id, owned by the caller.
    public BookingWithSpecs(Guid id, Guid ownerUserId)
        : base(x => x.Id == id && x.UserId == ownerUserId)
    {
        AddInclude(x => x.Slot);
    }

    // Admin: one booking by id, inside the request club. A booking of another club resolves to
    // nothing, which the caller turns into a 404 rather than a 403: the endpoint does not confirm
    // that another club's row exists. A factory rather than a constructor, because the player form
    // above already takes two ids.
    public static BookingWithSpecs ForClub(Guid id, Guid clubId)
        => new(x => x.Id == id && x.ClubId == clubId);

    // Player: own bookings, upcoming or past, paged.
    public BookingWithSpecs(Guid ownerUserId, bool upcoming, DateTime nowUtc, PaginationSpecification paging)
        : base(BuildOwnPredicate(ownerUserId, upcoming, nowUtc))
    {
        AddInclude(x => x.Slot);
        if (upcoming) ApplyOrderBy(x => x.Slot.StartsAt); else ApplyOrderByDescending(x => x.Slot.StartsAt);
        ApplyPaging(paging.Skip, paging.PageSize);
    }

    // Admin: filtered, searchable list, for one club. The club predicate is explicit as well as
    // filtered by the context, so the intent is visible in the query and not only in the context.
    public BookingWithSpecs(DateOnly? businessDate, string? status, string? search, DateTime nowUtc,
        PaginationSpecification paging, Guid clubId)
        : base(BuildAdminPredicate(businessDate, status, search, nowUtc, clubId))
    {
        AddInclude(x => x.Slot);
        ApplyOrderByDescending(x => x.Slot.StartsAt);
        ApplyPaging(paging.Skip, paging.PageSize);
    }

    private BookingWithSpecs(Expression<Func<Booking, bool>> criteria, bool includeUser = false) : base(criteria)
    {
        AddInclude(x => x.Slot);
        if (includeUser) AddInclude(x => x.User!);
    }

    // Confirmed bookings of the given players at one club (for the admin user list count).
    public static BookingWithSpecs ConfirmedOfUsers(IReadOnlyCollection<Guid> userIds, Guid clubId)
        => new(x => x.Status == BookingStatus.Confirmed && x.ClubId == clubId
                    && x.UserId != null && userIds.Contains(x.UserId.Value));

    // Held bookings whose timer ran out or whose slot has started (a hold never outlives the slot start).
    public static BookingWithSpecs ExpiredHolds(DateTime nowUtc)
        => new(x => x.Status == BookingStatus.Held
                    && ((x.HoldExpiresAt != null && x.HoldExpiresAt <= nowUtc) || x.Slot.StartsAt <= nowUtc));

    // Held bookings for one slot (to clear stale ones before a new hold).
    public static BookingWithSpecs HeldForSlot(Guid slotId)
        => new(x => x.SlotId == slotId && x.Status == BookingStatus.Held);

    // Confirmed bookings starting inside the reminder window that have not been reminded yet.
    public static BookingWithSpecs DueForReminder(DateTime nowUtc, DateTime horizonUtc)
        => new(x => x.Status == BookingStatus.Confirmed && x.ReminderSentAt == null && x.UserId != null
                    && x.Slot.StartsAt > nowUtc && x.Slot.StartsAt <= horizonUtc, includeUser: true);

    // Every booking of one player, for account deletion: the user foreign key is
    // SetNull, so a booking left behind would keep the player's name and phone.
    public static BookingWithSpecs AllOfUser(Guid userId) => new(x => x.UserId == userId);

    // Player limit checks. The club argument is the same club whose settings carry the limit, so
    // the limit and the count that enforces it can never disagree.
    public static BookingWithSpecs ActiveHoldsOf(Guid userId, DateTime nowUtc, Guid clubId)
        => new(x => x.UserId == userId && x.ClubId == clubId
                    && x.Status == BookingStatus.Held && x.HoldExpiresAt > nowUtc);

    public static BookingWithSpecs UpcomingConfirmedOf(Guid userId, DateTime nowUtc, Guid clubId)
        => new(x => x.UserId == userId && x.ClubId == clubId
                    && x.Status == BookingStatus.Confirmed && x.Slot.EndsAt > nowUtc);

    // Any booking on this slot that is Held or Confirmed.
    public static BookingWithSpecs ActiveForSlot(Guid slotId)
        => new(x => x.SlotId == slotId && (x.Status == BookingStatus.Held || x.Status == BookingStatus.Confirmed));

    private static Expression<Func<Booking, bool>> BuildOwnPredicate(Guid ownerUserId, bool upcoming, DateTime nowUtc)
        => upcoming
            ? x => x.UserId == ownerUserId
                   && (x.Status == BookingStatus.Confirmed || (x.Status == BookingStatus.Held && x.HoldExpiresAt > nowUtc))
                   && x.Slot.EndsAt > nowUtc
            : x => x.UserId == ownerUserId
                   && !((x.Status == BookingStatus.Confirmed || (x.Status == BookingStatus.Held && x.HoldExpiresAt > nowUtc))
                        && x.Slot.EndsAt > nowUtc);

    private static Expression<Func<Booking, bool>> BuildAdminPredicate(
        DateOnly? businessDate, string? status, string? search, DateTime nowUtc, Guid clubId)
    {
        var trimmed = search?.Trim();
        var statusFilter = status?.Trim().ToLowerInvariant();
        return x =>
            x.ClubId == clubId
            && (businessDate == null || x.Slot.BusinessDate == businessDate)
            && (string.IsNullOrEmpty(statusFilter)
                || (statusFilter == "upcoming" && x.Status == BookingStatus.Confirmed && x.Slot.EndsAt > nowUtc)
                || (statusFilter == "past" && x.Status == BookingStatus.Confirmed && x.Slot.EndsAt <= nowUtc)
                || (statusFilter == "cancelled" && x.Status == BookingStatus.Cancelled)
                || (statusFilter == "held" && x.Status == BookingStatus.Held && x.HoldExpiresAt > nowUtc))
            && (string.IsNullOrEmpty(trimmed)
                || x.CustomerName.Contains(trimmed)
                || x.CustomerPhone.Contains(trimmed));
    }
}
