using Marmah90.Data.Entities;

namespace Marmah90.Services.Helper;

// All time zone arithmetic for the pitch lives here. Storage is UTC, display is the pitch time zone.
public static class PitchClock
{
    public static TimeZoneInfo Zone(PitchSettings settings) => TimeZoneInfo.FindSystemTimeZoneById(settings.TimeZoneId);

    public static DateTime LocalToUtc(DateOnly date, TimeOnly time, TimeZoneInfo zone)
    {
        var local = DateTime.SpecifyKind(date.ToDateTime(time), DateTimeKind.Unspecified);
        if (zone.IsInvalidTime(local))
            local = local.AddHours(1);
        return TimeZoneInfo.ConvertTimeToUtc(local, zone);
    }

    public static DateTime ToLocal(DateTime utc, TimeZoneInfo zone)
        => TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), zone);

    public static bool IsOvernight(PitchSettings s) => s.CloseTime <= s.OpenTime;

    // A 1 AM slot belongs to the previous evening's business date.
    public static DateOnly BusinessDateOf(DateTime utc, PitchSettings s)
    {
        var local = ToLocal(utc, Zone(s));
        var date = DateOnly.FromDateTime(local);
        return IsOvernight(s) && TimeOnly.FromDateTime(local) < s.CloseTime ? date.AddDays(-1) : date;
    }

    public static DateOnly TodayBusinessDate(DateTime nowUtc, PitchSettings s) => BusinessDateOf(nowUtc, s);

    // Fixed, back-to-back slots from OpenTime; the last one must end by CloseTime.
    public static List<(DateTime StartsAt, DateTime EndsAt)> SlotTimesFor(DateOnly businessDate, PitchSettings s)
    {
        var zone = Zone(s);
        var start = DateTime.SpecifyKind(businessDate.ToDateTime(s.OpenTime), DateTimeKind.Unspecified);
        var closeDate = IsOvernight(s) ? businessDate.AddDays(1) : businessDate;
        var end = DateTime.SpecifyKind(closeDate.ToDateTime(s.CloseTime), DateTimeKind.Unspecified);
        var length = TimeSpan.FromMinutes(s.SlotMinutes);

        var result = new List<(DateTime, DateTime)>();
        for (var cursor = start; cursor + length <= end; cursor += length)
        {
            var from = LocalToUtc(DateOnly.FromDateTime(cursor), TimeOnly.FromDateTime(cursor), zone);
            result.Add((from, from + length));
        }
        return result;
    }

    public static DateTime Utc(DateTime value) => DateTime.SpecifyKind(value, DateTimeKind.Utc);
}
