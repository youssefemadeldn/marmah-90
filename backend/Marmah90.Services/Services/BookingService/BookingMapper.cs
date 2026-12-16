using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Services.Helper;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Services.BookingService.Dtos;

namespace Marmah90.Services.Services.BookingService;

public static class BookingMapper
{
    // A Held booking whose timer ran out reads as Expired even before the job flips it.
    public static string EffectiveStatus(Booking b, DateTime nowUtc)
        => b.Status == BookingStatus.Held && b.HoldExpiresAt <= nowUtc
            ? nameof(BookingStatus.Expired)
            : b.Status.ToString();

    public static DateTime? CanCancelUntil(Booking b, PitchSettings s, DateTime nowUtc)
    {
        if (b.Status == BookingStatus.Held && b.HoldExpiresAt > nowUtc)
            return PitchClock.Utc(b.HoldExpiresAt!.Value);

        if (b.Status != BookingStatus.Confirmed) return null;

        var until = b.CreatedAt.AddMinutes(s.PlayerCancelMinutes);
        return until > nowUtc ? PitchClock.Utc(until) : null;
    }

    private static BookingSlotDto SlotOf(Booking b) => new()
    {
        Id = b.Slot.Id,
        StartsAt = PitchClock.Utc(b.Slot.StartsAt),
        EndsAt = PitchClock.Utc(b.Slot.EndsAt),
    };

    public static BookingDetailsDto ToDetails(Booking b, PitchSettings s, DateTime nowUtc, Club? club = null, MediaUrlResolver? media = null) => new()
    {
        Id = b.Id,
        Slot = SlotOf(b),
        Status = EffectiveStatus(b, nowUtc),
        Price = b.PriceAtBooking,
        HoldExpiresAt = b.HoldExpiresAt is null ? null : PitchClock.Utc(b.HoldExpiresAt.Value),
        ConfirmedAt = b.ConfirmedAt is null ? null : PitchClock.Utc(b.ConfirmedAt.Value),
        CanCancelUntil = CanCancelUntil(b, s, nowUtc),
        CancelledBy = b.CancelledBy?.ToString(),
        CancelledAt = b.CancelledAt is null ? null : PitchClock.Utc(b.CancelledAt.Value),
        CancelReason = b.CancelReason,
        CreatedAt = PitchClock.Utc(b.CreatedAt),
        ClubName = club?.Name,
        ClubNameAr = club?.NameAr,
        ClubLogoUrl = media is null ? club?.LogoUrl : media.Resolve(club?.LogoUrl),
    };

    public static BookingProfileDto ToProfile(Booking b, PitchSettings s, DateTime nowUtc, Club? club = null, MediaUrlResolver? media = null) => new()
    {
        Id = b.Id,
        Slot = SlotOf(b),
        Status = EffectiveStatus(b, nowUtc),
        Price = b.PriceAtBooking,
        HoldExpiresAt = b.HoldExpiresAt is null ? null : PitchClock.Utc(b.HoldExpiresAt.Value),
        CanCancelUntil = CanCancelUntil(b, s, nowUtc),
        CancelledBy = b.CancelledBy?.ToString(),
        ClubName = club?.Name,
        ClubNameAr = club?.NameAr,
        ClubLogoUrl = media is null ? club?.LogoUrl : media.Resolve(club?.LogoUrl),
    };

    public static AdminBookingDetailsDto ToAdminDetails(Booking b, DateTime nowUtc) => new()
    {
        Id = b.Id,
        Slot = SlotOf(b),
        BusinessDate = b.Slot.BusinessDate,
        CustomerName = b.CustomerName,
        CustomerPhone = b.CustomerPhone,
        Status = EffectiveStatus(b, nowUtc),
        Price = b.PriceAtBooking,
        CreatedByAdmin = b.CreatedByAdmin,
        UserId = b.UserId,
        HoldExpiresAt = b.HoldExpiresAt is null ? null : PitchClock.Utc(b.HoldExpiresAt.Value),
        ConfirmedAt = b.ConfirmedAt is null ? null : PitchClock.Utc(b.ConfirmedAt.Value),
        CancelledBy = b.CancelledBy?.ToString(),
        CancelledAt = b.CancelledAt is null ? null : PitchClock.Utc(b.CancelledAt.Value),
        CancelReason = b.CancelReason,
        CreatedAt = PitchClock.Utc(b.CreatedAt),
    };

    public static AdminBookingProfileDto ToAdminProfile(Booking b, DateTime nowUtc) => new()
    {
        Id = b.Id,
        Slot = SlotOf(b),
        CustomerName = b.CustomerName,
        CustomerPhone = b.CustomerPhone,
        Status = EffectiveStatus(b, nowUtc),
        Price = b.PriceAtBooking,
    };
}
