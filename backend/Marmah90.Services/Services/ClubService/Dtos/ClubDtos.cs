namespace Marmah90.Services.Services.ClubService.Dtos;

/// <summary>A club as its own admin sees it, for the header and the club screen.</summary>
public class ClubProfileDto
{
    public required Guid Id { get; init; }
    public required string Name { get; init; }
    public string? NameAr { get; init; }
    public string? LogoUrl { get; init; }
    public string? CoverUrl { get; init; }

    /// <summary>The club's gallery, in the order the admin set. Empty for a club with no pictures, which is
    /// every club today.</summary>
    public IReadOnlyList<ClubGalleryImageDto> GalleryImages { get; init; } = [];
    public string? Description { get; init; }
    public string? AddressLine { get; init; }
    public string? City { get; init; }
    public string? ContactPhone { get; init; }
    public required string Status { get; init; }
}

/// <summary>One picture in a club's gallery.</summary>
public class ClubGalleryImageDto
{
    public required Guid Id { get; init; }
    public required string Url { get; init; }
    public required int SortOrder { get; init; }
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

/// <summary>What Register Your Club collects. Nothing else is asked for in phase C.</summary>
public class CreateClubRequestDto
{
    public required string ClubName { get; init; }
    public required string ContactPhone { get; init; }
    public required string AddressLine { get; init; }
    public required string City { get; init; }
    public required string ContactName { get; init; }
    public required string ContactEmail { get; init; }
    public string? Note { get; init; }
}

/// <summary>The receipt the form shows, with the two-business-day commitment.</summary>
public class ClubRequestResultDto
{
    public required Guid ClubId { get; init; }
    public required int ResponseDays { get; init; }
}

/// <summary>A club as a player sees it in the marketplace.</summary>
public class ClubCardDto
{
    public required Guid Id { get; init; }
    public required string Name { get; init; }
    public string? NameAr { get; init; }
    public string? LogoUrl { get; init; }

    /// <summary>The club's cover, the wide picture behind the header. Carried because the accepted goal
    /// G-MEDIA-09 says a removed cover stops rendering in both apps, and a player app cannot fail that
    /// goal without the field.</summary>
    public string? CoverUrl { get; init; }

    public string? Description { get; init; }
    public string? City { get; init; }
}
