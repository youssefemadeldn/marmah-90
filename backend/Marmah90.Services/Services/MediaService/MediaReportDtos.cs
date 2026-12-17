namespace Marmah90.Services.Services.MediaService;

/// <summary>What a player sends to report a picture. The reporter is never in the body: it comes from the
/// token, so nobody can file a report in someone else's name.</summary>
public class ReportMediaDto
{
    public required Guid MediaAssetId { get; init; }

    /// <summary>NotThem, Inappropriate or Other. A string so a bad value is a validation answer and not a
    /// silent default.</summary>
    public required string Reason { get; init; }

    public string? Note { get; init; }

    /// <summary>The card it was reported from, when there was one.</summary>
    public Guid? SlotId { get; init; }
}

public class MediaReportDto
{
    public required Guid Id { get; init; }
    public required Guid MediaAssetId { get; init; }
    public string? Url { get; init; }
    public required Guid ReporterUserId { get; init; }
    public required Guid ReportedUserId { get; init; }
    public Guid? SlotId { get; init; }
    public required string Reason { get; init; }
    public string? Note { get; init; }
    public required DateTime CreatedAt { get; init; }
    public DateTime? ReviewedAt { get; init; }
    public string? Outcome { get; init; }
}
