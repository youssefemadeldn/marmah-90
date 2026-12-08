namespace Marmah90.Services.Services.VenueHistoryService.Dtos;

/// <summary>
/// One business day of the venue's own record of bookings. Every number here
/// comes from <c>VenueBookingRecords</c>, which holds no personal data, so none
/// of them drop when a player deletes their account.
/// </summary>
public class VenueHistoryDayDto
{
    public DateOnly Date { get; init; }

    /// <summary>Bookings that stood: still Confirmed. This is the count the venue thinks of as its bookings.</summary>
    public int Booked { get; init; }

    /// <summary>Bookings that were cancelled by the player, by the venue, or by the system.</summary>
    public int Cancelled { get; init; }

    /// <summary>Holds that were never confirmed and ran out. These never became bookings.</summary>
    public int Expired { get; init; }

    /// <summary>Holds still running at the moment of the read.</summary>
    public int Held { get; init; }

    /// <summary>Every record on the day: Booked + Cancelled + Expired + Held.</summary>
    public int Total { get; init; }

    /// <summary>Money from bookings that stood: the price of every Confirmed record. Cancelled and expired rows carry their price but are not money.</summary>
    public decimal Revenue { get; init; }
}

public class VenueHistorySummaryDto
{
    public DateOnly From { get; init; }
    public DateOnly To { get; init; }
    public int Booked { get; init; }
    public int Cancelled { get; init; }
    public int Expired { get; init; }
    public int Held { get; init; }
    public int Total { get; init; }
    public decimal Revenue { get; init; }
    public IReadOnlyList<VenueHistoryDayDto> Days { get; init; } = [];
}
