namespace Marmah90.Data.Entities;

public class Slot
{
    public Guid Id { get; set; }

    /// <summary>
    /// The tenant key of the schedule. Nullable until the enforcement migration makes it
    /// required: the column has to exist and be fillable before anything can fill it.
    /// </summary>
    public Guid? ClubId { get; set; }

    /// <summary>Which pitch of that club this slot belongs to. Nullable until M3, as ClubId is.</summary>
    public Guid? PitchId { get; set; }

    public DateOnly BusinessDate { get; set; }
    public DateTime StartsAt { get; set; }
    public DateTime EndsAt { get; set; }
    public decimal Price { get; set; }
    public bool IsClosed { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<Booking> Bookings { get; set; } = [];
    public Pitch Pitch { get; set; } = null!;
}
