namespace Marmah90.Services.Services.ClubService.Dtos;

/// <summary>A club as its own admin sees it, for the header and the club screen.</summary>
public class ClubProfileDto
{
    public required Guid Id { get; init; }
    public required string Name { get; init; }
    public string? NameAr { get; init; }
    public string? LogoUrl { get; init; }
    public string? Description { get; init; }
    public string? AddressLine { get; init; }
    public string? City { get; init; }
    public string? ContactPhone { get; init; }
    public required string Status { get; init; }
}

/// <summary>
/// What a club admin may change about its own club. Status, commission rate and the logo are
/// deliberately absent: they are platform-owned until phase D adds logo upload, so a body that
/// carries them changes nothing rather than being silently honoured.
/// </summary>
public class UpdateClubDto
{
    public string? Name { get; init; }
    public string? NameAr { get; init; }
    public string? Description { get; init; }
    public string? AddressLine { get; init; }
    public string? City { get; init; }
    public string? ContactPhone { get; init; }
}
