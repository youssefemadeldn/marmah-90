namespace Marmah90.Data.Entities;

public class PitchSettings
{
    public Guid Id { get; set; }
    public string Name { get; set; } = "Marmah 90";
    public string? NameAr { get; set; }
    public TimeOnly OpenTime { get; set; } = new(15, 0);
    public TimeOnly CloseTime { get; set; } = new(2, 0);
    public int SlotMinutes { get; set; } = 90;
    public decimal DefaultPrice { get; set; } = 200m;
    public int HoldMinutes { get; set; } = 10;
    public string TimeZoneId { get; set; } = "Africa/Cairo";
    public string ContactPhone { get; set; } = "0112 4505002";
    public int ReminderMinutesBefore { get; set; } = 60;
    public int PlayerCancelMinutes { get; set; } = 10;
    public int? BookingWindowDays { get; set; } = 14;
    public int? MaxActiveHoldsPerPlayer { get; set; } = 1;
    public int? MaxUpcomingBookingsPerPlayer { get; set; } = 3;
}
