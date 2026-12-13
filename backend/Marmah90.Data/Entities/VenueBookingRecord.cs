using Marmah90.Data.Enums;

namespace Marmah90.Data.Entities;

/// <summary>
/// The venue's own record of one booking: which slot, which day, which price, and
/// how the booking ended.
///
/// It is deliberately separate from <see cref="Booking"/> and holds nothing about
/// a person: no user id, no name, no phone, no cancel reason, and no foreign key
/// to anything. So when a player deletes their account the personal booking rows
/// go and this record stays, and there is no field here that could later be
/// missed, because none ever held a name.
///
/// One row per booking, kept current by the context whenever a booking is added
/// or changed (see <c>Marmah90DbContext.RecordVenueHistory</c>). A booking that is
/// confirmed and then cancelled is still one row, ending as Cancelled, so nothing
/// is counted twice.
/// </summary>
public class VenueBookingRecord
{
    public Guid Id { get; set; }

    /// <summary>
    /// Which club's numbers this record counts towards. A foreign key to Clubs only: club rows
    /// are never deleted, so it does not undermine the no-FK property this table exists for.
    /// </summary>
    public Guid? ClubId { get; set; }

    /// <summary>
    /// The booking this record stands for. Not a foreign key: the booking row is
    /// deleted with the account, and this record has to outlive it.
    /// </summary>
    public Guid BookingId { get; set; }

    public Guid SlotId { get; set; }

    /// <summary>Copied from the slot, so the record still says which day it was on after the slot is gone.</summary>
    public DateOnly BusinessDate { get; set; }

    public DateTime StartsAt { get; set; }
    public DateTime EndsAt { get; set; }

    /// <summary>The price the booking was made at, not the slot's price today.</summary>
    public decimal Price { get; set; }

    /// <summary>How the booking stands: Held, Confirmed, Cancelled or Expired.</summary>
    public BookingStatus Status { get; set; }

    /// <summary>Whether the venue entered the booking itself, rather than a player booking it.</summary>
    public bool CreatedByAdmin { get; set; }

    public DateTime RecordedAt { get; set; }
    public DateTime UpdatedAt { get; set; }
}
