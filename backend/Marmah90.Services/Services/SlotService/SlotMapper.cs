using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Services.Helper;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Services.SlotService.Dtos;

namespace Marmah90.Services.Services.SlotService;

public static class SlotMapper
{
    public static Booking? ActiveBooking(Slot slot, DateTime nowUtc)
        => slot.Bookings.FirstOrDefault(b => b.Status == BookingStatus.Confirmed
                                             || (b.Status == BookingStatus.Held && b.HoldExpiresAt > nowUtc));

    public static SlotStatus StatusOf(Slot slot, DateTime nowUtc)
    {
        // One lifecycle for every screen: a slot is Past only once it has ENDED.
        // Between start and end a booked slot is InProgress; an unbooked one is ClosedForBooking
        // (players can no longer hold it, admins can still add walk-ins until EndsAt).
        if (slot.EndsAt <= nowUtc) return SlotStatus.Past;
        if (slot.IsClosed) return SlotStatus.Closed;
        var active = ActiveBooking(slot, nowUtc);
        if (slot.StartsAt <= nowUtc)
            return active?.Status == BookingStatus.Confirmed ? SlotStatus.InProgress : SlotStatus.ClosedForBooking;
        return active?.Status switch
        {
            BookingStatus.Held => SlotStatus.Held,
            BookingStatus.Confirmed => SlotStatus.Booked,
            _ => SlotStatus.Available,
        };
    }

    public static SlotProfileDto ToProfile(Slot slot, DateTime nowUtc, MediaUrlResolver? media = null)
    {
        var active = ActiveBooking(slot, nowUtc);
        return new()
        {
            Id = slot.Id,
            StartsAt = PitchClock.Utc(slot.StartsAt),
            EndsAt = PitchClock.Utc(slot.EndsAt),
            Price = slot.Price,
            Status = StatusOf(slot, nowUtc),
            BookedByName = active is null ? null
                : active.User?.Nickname ?? (active.CreatedByAdmin ? active.CustomerName : null),
            BookedByAvatarUrl = media is null ? active?.User?.AvatarUrl : media.Resolve(active?.User?.AvatarUrl),
        };
    }

    public static AdminSlotDto ToAdmin(Slot slot, DateTime nowUtc)
    {
        var active = ActiveBooking(slot, nowUtc);
        return new AdminSlotDto
        {
            Id = slot.Id,
            BusinessDate = slot.BusinessDate,
            StartsAt = PitchClock.Utc(slot.StartsAt),
            EndsAt = PitchClock.Utc(slot.EndsAt),
            Price = slot.Price,
            IsClosed = slot.IsClosed,
            Status = StatusOf(slot, nowUtc),
            Booking = active is null ? null : new AdminBookingInfoDto
            {
                Id = active.Id,
                CustomerName = active.CustomerName,
                CustomerPhone = active.CustomerPhone,
                Status = active.Status.ToString(),
            },
        };
    }
}
