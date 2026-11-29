namespace Marmah90.Services.Services.SettingsService.Dtos;

public class PitchInfoDto
{
    public required string Name { get; init; }
    public required string ContactPhone { get; init; }
    public required int PlayerCancelMinutes { get; init; }
    public required DateOnly TodayBusinessDate { get; init; }
    public int? BookingWindowDays { get; init; }
}

public class SettingsDetailsDto
{
    public required string Name { get; init; }
    public string? NameAr { get; init; }
    public required string OpenTime { get; init; }
    public required string CloseTime { get; init; }
    public required int SlotMinutes { get; init; }
    public required decimal DefaultPrice { get; init; }
    public required int HoldMinutes { get; init; }
    public required string TimeZoneId { get; init; }
    public required string ContactPhone { get; init; }
    public required int ReminderMinutesBefore { get; init; }
    public required int PlayerCancelMinutes { get; init; }
    public int? BookingWindowDays { get; init; }
    public int? MaxActiveHoldsPerPlayer { get; init; }
    public int? MaxUpcomingBookingsPerPlayer { get; init; }
}

public class UpdateSettingsDto
{
    public required string Name { get; init; }
    public string? NameAr { get; init; }
    public required string OpenTime { get; init; }
    public required string CloseTime { get; init; }
    public required int SlotMinutes { get; init; }
    public required decimal DefaultPrice { get; init; }
    public required int HoldMinutes { get; init; }
    public required string ContactPhone { get; init; }
    public required int ReminderMinutesBefore { get; init; }
    public required int PlayerCancelMinutes { get; init; }
    public int? BookingWindowDays { get; init; }
    public int? MaxActiveHoldsPerPlayer { get; init; }
    public int? MaxUpcomingBookingsPerPlayer { get; init; }
}
