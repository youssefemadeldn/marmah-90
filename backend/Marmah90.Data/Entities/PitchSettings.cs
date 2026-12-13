namespace Marmah90.Data.Entities;

public class PitchSettings
{
    public Guid Id { get; set; }

    /// <summary>One settings row per club. Nullable until M3, as every tenant column is.</summary>
    public Guid? ClubId { get; set; }

    // No compiled-in venue name: the name is data, supplied by the seed and editable by the
    // club admin. It stays the player-facing label through phase B and is dropped in phase C,
    // when the player app reads the club object instead.
    public string Name { get; set; } = string.Empty;
    public string? NameAr { get; set; }
    public TimeOnly OpenTime { get; set; } = new(15, 0);
    public TimeOnly CloseTime { get; set; } = new(2, 0);
    public int SlotMinutes { get; set; } = 90;
    public decimal DefaultPrice { get; set; } = 200m;
    public int HoldMinutes { get; set; } = 10;
    public string TimeZoneId { get; set; } = "Africa/Cairo";
    // No compiled-in phone either: the venue's number lives on the club row and in this row
    // as data, never in the build.
    public string ContactPhone { get; set; } = string.Empty;
    public int ReminderMinutesBefore { get; set; } = 60;
    public int PlayerCancelMinutes { get; set; } = 10;
    public int? BookingWindowDays { get; set; } = 14;
    public int? MaxActiveHoldsPerPlayer { get; set; } = 1;
    public int? MaxUpcomingBookingsPerPlayer { get; set; } = 3;
}
