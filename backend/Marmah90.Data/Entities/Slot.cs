namespace Marmah90.Data.Entities;

public class Slot
{
    public Guid Id { get; set; }

    /// <summary>The tenant key of the schedule. Required since M3, which enforced it.</summary>
    public Guid ClubId { get; set; }

    /// <summary>Which pitch of that club this slot belongs to.</summary>
    public Guid PitchId { get; set; }

    public DateOnly BusinessDate { get; set; }
    public DateTime StartsAt { get; set; }
    public DateTime EndsAt { get; set; }
    public decimal Price { get; set; }
    public bool IsClosed { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<Booking> Bookings { get; set; } = [];
    public Pitch Pitch { get; set; } = null!;
}
