using Marmah90.Services.Services.SlotService.Dtos;

namespace Marmah90.Services.Services.BookingService.Dtos;

public class BookingSlotDto
{
    public required Guid Id { get; init; }
    public required DateTime StartsAt { get; init; }
    public required DateTime EndsAt { get; init; }
}

// Details shape (single booking). Status is the effective one: a Held booking past its timer reads Expired.
public class BookingDetailsDto
{
    public required Guid Id { get; init; }
    public required BookingSlotDto Slot { get; init; }
    public required string Status { get; init; }
    public required decimal Price { get; init; }
    public DateTime? HoldExpiresAt { get; init; }
    public DateTime? ConfirmedAt { get; init; }
    public DateTime? CanCancelUntil { get; init; }
    public string? CancelledBy { get; init; }
    public DateTime? CancelledAt { get; init; }
    public string? CancelReason { get; init; }
    public required DateTime CreatedAt { get; init; }

    // Which club the booking is with. The marketplace shows several, so the confirmation has to
    // say which one.
    public string? ClubName { get; init; }

    /// The club's own Arabic name, so an Arabic screen shows the club the way the club writes it.
    public string? ClubNameAr { get; init; }
    public string? ClubLogoUrl { get; init; }
}

// List-row shape for the player's own bookings.
public class BookingProfileDto
{
    public required Guid Id { get; init; }
    public required BookingSlotDto Slot { get; init; }
    public required string Status { get; init; }
    public required decimal Price { get; init; }
    public DateTime? HoldExpiresAt { get; init; }
    public DateTime? CanCancelUntil { get; init; }
    public string? CancelledBy { get; init; }

    /// A player can book at more than one club, so a booking card has to name the club it is at.
    public string? ClubName { get; init; }

    /// The club's own Arabic name, so an Arabic screen shows the club the way the club writes it.
    public string? ClubNameAr { get; init; }
    public string? ClubLogoUrl { get; init; }
}

public class AdminBookingDetailsDto
{
    public required Guid Id { get; init; }
    public required BookingSlotDto Slot { get; init; }
    public required DateOnly BusinessDate { get; init; }
    public required string CustomerName { get; init; }
    public required string CustomerPhone { get; init; }
    public required string Status { get; init; }
    public required decimal Price { get; init; }
    public required bool CreatedByAdmin { get; init; }
    public Guid? UserId { get; init; }
    public DateTime? HoldExpiresAt { get; init; }
    public DateTime? ConfirmedAt { get; init; }
    public string? CancelledBy { get; init; }
    public DateTime? CancelledAt { get; init; }
    public string? CancelReason { get; init; }
    public required DateTime CreatedAt { get; init; }
}

public class AdminBookingProfileDto
{
    public required Guid Id { get; init; }
    public required BookingSlotDto Slot { get; init; }
    public required string CustomerName { get; init; }
    public required string CustomerPhone { get; init; }
    public required string Status { get; init; }
    public required decimal Price { get; init; }
}

public class HoldBookingDto
{
    public required Guid SlotId { get; init; }
}

public class CreateAdminBookingDto
{
    public required Guid SlotId { get; init; }
    public required string CustomerName { get; init; }
    public required string CustomerPhone { get; init; }
}

public class CancelBookingDto
{
    public string? Reason { get; init; }
}
