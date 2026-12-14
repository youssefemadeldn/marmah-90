namespace Marmah90.Data.Entities;

public class PitchSettings
{
    public Guid Id { get; set; }

    /// <summary>One settings row per club.</summary>
    public Guid ClubId { get; set; }

    // The venue name lives on the club row. This row keeps only what is the pitch's own.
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
