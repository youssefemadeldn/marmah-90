namespace Marmah90.Services.Services.SlotService.Dtos;

public enum SlotStatus { Available, Held, Booked, InProgress, ClosedForBooking, Closed, Past }

public class SlotProfileDto
{
    public required Guid Id { get; init; }
    public required DateTime StartsAt { get; init; }
    public required DateTime EndsAt { get; init; }
    public required decimal Price { get; init; }
    public required SlotStatus Status { get; init; }
    /// <summary>Nickname of the player who booked, the admin-typed name for walk-ins, or null.</summary>
    public string? BookedByName { get; init; }

    /// <summary>The booking player's photo, when they set one. Public, like the nickname beside it.
    /// Added on his instruction of 16 December: a player's photo is visible to every user type, and the
    /// board card is the one place a player sees another player.</summary>
    public string? BookedByAvatarUrl { get; init; }

    /// <summary>The asset row behind that photo, so a card can name the picture it draws and a player can
    /// report it (G-MEDIA-10). Null when there is no photo, and null for a viewer who reported it: a card
    /// must not offer a report for a picture it is not drawing.</summary>
    public Guid? BookedByAvatarAssetId { get; init; }
}

public class SlotDayDto
{
    public required DateOnly Date { get; init; }
    public required int AvailableCount { get; init; }
}

public class AdminBookingInfoDto
{
    public required Guid Id { get; init; }
    public required string CustomerName { get; init; }
    public required string CustomerPhone { get; init; }
    public required string Status { get; init; }
}

public class AdminSlotDto
{
    public required Guid Id { get; init; }
    public required DateOnly BusinessDate { get; init; }
    public required DateTime StartsAt { get; init; }
    public required DateTime EndsAt { get; init; }
    public required decimal Price { get; init; }
    public required bool IsClosed { get; init; }
    public required SlotStatus Status { get; init; }
    public AdminBookingInfoDto? Booking { get; init; }
}

public class CreateSlotDto
{
    public required DateTime StartsAt { get; init; }
    public required DateTime EndsAt { get; init; }
    public required decimal Price { get; init; }
}

public class UpdateSlotDto
{
    public DateTime? StartsAt { get; init; }
    public DateTime? EndsAt { get; init; }
    public decimal? Price { get; init; }
    public bool? IsClosed { get; init; }
}

public class GenerateSlotsDto
{
    public required DateOnly FromDate { get; init; }
    public required DateOnly ToDate { get; init; }
}

public class GenerateSlotsResultDto
{
    public required int Created { get; init; }
    public required int Skipped { get; init; }
}

public class BulkPriceDto
{
    public required DateOnly FromDate { get; init; }
    public required DateOnly ToDate { get; init; }
    public List<DayOfWeek>? Weekdays { get; init; }
    public TimeOnly? FromTime { get; init; }
    public TimeOnly? ToTime { get; init; }
    public required decimal Price { get; init; }
}

public class BulkPriceResultDto
{
    public required int Updated { get; init; }
}
