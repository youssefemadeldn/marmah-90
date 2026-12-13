using System.ComponentModel.DataAnnotations;
using Marmah90.Data.Enums;

namespace Marmah90.Data.Entities;

public class Booking
{
    public Guid Id { get; set; }
    public Guid SlotId { get; set; }

    /// <summary>
    /// Denormalised from the slot, so the admin lists, revenue and isolation do not need a
    /// join, and the composite foreign key to Slots(Id, ClubId) makes a booking whose club
    /// disagrees with its slot impossible at the database level.
    /// </summary>
    public Guid? ClubId { get; set; }

    public Guid? UserId { get; set; }

    [MaxLength(100)]
    public string CustomerName { get; set; } = string.Empty;

    [MaxLength(20)]
    public string CustomerPhone { get; set; } = string.Empty;

    public BookingStatus Status { get; set; }
    public decimal PriceAtBooking { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? HoldExpiresAt { get; set; }
    public DateTime? ConfirmedAt { get; set; }
    public DateTime? ReminderSentAt { get; set; }
    public DateTime? CancelledAt { get; set; }
    public CancelledBy? CancelledBy { get; set; }
    public Guid? CancelledByUserId { get; set; }

    [MaxLength(200)]
    public string? CancelReason { get; set; }

    public bool CreatedByAdmin { get; set; }

    [ConcurrencyCheck]
    public Guid RowVersion { get; set; } = Guid.NewGuid();

    public Slot Slot { get; set; } = null!;
    public Club Club { get; set; } = null!;
    public AppUser? User { get; set; }
}
