namespace Marmah90.Data.Entities;

/// <summary>Why a picture was reported. The list is short on purpose: a reviewer reads a reason, not a
/// paragraph, and the note carries whatever the person wanted to add.</summary>
public enum MediaReportReason
{
    /// <summary>The picture is not the person it claims to be.</summary>
    NotThem = 0,

    /// <summary>The picture itself is not something a board should show.</summary>
    Inappropriate = 1,

    Other = 2,
}

/// <summary>
/// One person's report of one picture. It is not a takedown and it does not change what anyone else sees:
/// the reporter stops being shown that picture, and the row is what a reviewer reads. Taking a picture down
/// for everyone is the super admin's job (G-MEDIA-09) and has its own row on <see cref="MediaAsset"/>.
/// </summary>
public class MediaReport
{
    public Guid Id { get; set; }

    /// <summary>The picture that was reported. Always a person's photo: a club's logo has no reporter.</summary>
    /// <summary>The picture that was reported.</summary>
    public Guid MediaAssetId { get; set; }

    public MediaAsset? MediaAsset { get; set; }

    /// <summary>Who reported it, from the token and never from the body.</summary>
    public Guid ReporterUserId { get; set; }

    /// <summary>Whose picture it is, copied from the asset's owner so a reviewer does not have to join for it.</summary>
    public Guid ReportedUserId { get; set; }

    /// <summary>The card it was reported from, when it was reported from one, so a reviewer sees the context.</summary>
    public Guid? SlotId { get; set; }

    public MediaReportReason Reason { get; set; }

    public string? Note { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public DateTime? ReviewedAt { get; set; }

    public Guid? ReviewedByUserId { get; set; }

    /// <summary>What the reviewer decided, in their own words. Null while the report is open.</summary>
    public string? Outcome { get; set; }
}
