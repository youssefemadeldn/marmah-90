namespace Marmah90.Services.Services.SuperAdminService.Dtos;

public class SuperAdminClubDto
{
    public required Guid Id { get; init; }
    public required string Name { get; init; }
    public string? NameAr { get; init; }
    public string? LogoUrl { get; init; }
    public string? Description { get; init; }
    public string? AddressLine { get; init; }
    public string? City { get; init; }
    public string? ContactPhone { get; init; }
    public string? ContactName { get; init; }
    public string? ContactEmail { get; init; }
    public string? Note { get; init; }
    public required string Status { get; init; }
    public decimal? CommissionRate { get; init; }
    public required DateTime CreatedAt { get; init; }
}

public class CreateClubDto
{
    public required string Name { get; init; }
    public string? NameAr { get; init; }
    public string? City { get; init; }
    public string? AddressLine { get; init; }
    public string? ContactPhone { get; init; }
    public string? LogoUrl { get; init; }
    /// <summary>ACTIVE or INACTIVE. A super admin never creates a PENDING club by hand.</summary>
    public string? Status { get; init; }
}

public class UpdateClubBySuperAdminDto
{
    public string? Name { get; init; }
    public string? NameAr { get; init; }
    public string? Description { get; init; }
    public string? AddressLine { get; init; }
    public string? City { get; init; }
    public string? ContactPhone { get; init; }
    public string? LogoUrl { get; init; }
    public string? Status { get; init; }
    public decimal? CommissionRate { get; init; }
}

public class CreateClubAdminDto
{
    public required Guid ClubId { get; init; }
    public required string FullName { get; init; }
    public required string Email { get; init; }
    public string? Phone { get; init; }
}

public class ClubAdminDto
{
    public required Guid Id { get; init; }
    public required Guid ClubId { get; init; }
    public required string FullName { get; init; }
    public required string Email { get; init; }
    public string? Phone { get; init; }
    public required bool IsBlocked { get; init; }
}

public class RejectClubRequestDto
{
    public required string Reason { get; init; }
}

/// <summary>The platform's totals, and the same totals per club. Computed on demand: a stored copy
/// would be a second source of truth with nothing keeping it honest.</summary>
public class SuperAdminMetricsDto
{
    public required PlatformTotalsDto Totals { get; init; }
    public required IReadOnlyList<ClubMetricsDto> Clubs { get; init; }
}

public class PlatformTotalsDto
{
    public required int ClubsActive { get; init; }
    public required int ClubsPending { get; init; }
    public required int ClubsInactive { get; init; }
    public required int BookingsConfirmed { get; init; }
    public required int BookingsCancelled { get; init; }
    public required int BookingsInLast30Days { get; init; }
    public required int PlayersWhoBooked { get; init; }
    public required int SlotsAhead { get; init; }
}

public class ClubMetricsDto
{
    public required Guid ClubId { get; init; }
    public required string ClubName { get; init; }
    public required string Status { get; init; }
    public required int BookingsConfirmed { get; init; }
    public required int BookingsCancelled { get; init; }
    public required int BookingsInLast30Days { get; init; }
    public required int PlayersWhoBooked { get; init; }
    public required int SlotsAhead { get; init; }
    public DateTime? LastBookingAt { get; init; }
}

/// <summary>One of a club's pictures as the platform sees it: what it is, where it draws, and whether it
/// is still in use.</summary>
public class SuperAdminMediaDto
{
    public required Guid Id { get; init; }
    public required string Surface { get; init; }
    public required string Status { get; init; }
    /// <summary>Whether the club still draws this picture. Answered by the club's pointer, not by
    /// <see cref="Status"/>: a picture that was replaced keeps its row and stays Active, because the row
    /// is the record of what a picture replaced. A gallery row is in use while it is Active.</summary>
    public required bool InUse { get; init; }
    public string? Url { get; init; }
    public required int Bytes { get; init; }
    public required int SortOrder { get; init; }
    public DateTime? RemovedAt { get; init; }
}
