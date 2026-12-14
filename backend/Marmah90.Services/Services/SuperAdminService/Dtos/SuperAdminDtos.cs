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
