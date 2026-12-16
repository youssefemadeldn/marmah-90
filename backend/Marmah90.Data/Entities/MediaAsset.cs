namespace Marmah90.Data.Entities;

/// <summary>Who a picture belongs to. A club's picture and a person's picture have different rules,
/// and a row that says which is what lets one table hold both.</summary>
public enum MediaOwnerType
{
    Club = 0,
    User = 1,
}

/// <summary>Which slot a picture fills, and therefore which size cap and which pointer column apply.</summary>
public enum MediaSurface
{
    ClubLogo = 0,
    ClubCover = 1,
    ClubGallery = 2,
    UserAvatar = 3,
}

/// <summary>
/// Active means the object exists and nobody has removed it. It does NOT mean the club draws it: a
/// picture that was replaced keeps its row and stays Active, because the row is the record of what a
/// picture replaced. "What is drawn" is the pointer on the owning row (Clubs.LogoUrl, Clubs.CoverUrl,
/// AppUser.AvatarUrl), and a gallery picture is in use while it is Active. Never filter on
/// Status = Active to answer "is this in use" - the staging club had three Active logos after three
/// uploads, all of them looking equally present to a reader that did.
/// </summary>
public enum MediaStatus
{
    Active = 0,
    Removed = 1,
}

/// <summary>
/// One stored picture: where it lives, who put it there, and whether it is still in use. The pointer
/// column on the owning row (Clubs.LogoUrl, AppUser.AvatarUrl) answers "what do I draw"; this row
/// answers "who uploaded this, when, and what did it replace", which is the first question after a
/// complaint.
/// </summary>
public class MediaAsset
{
    public Guid Id { get; set; }

    public MediaOwnerType OwnerType { get; set; }

    /// <summary>The club id or the user id, depending on OwnerType.</summary>
    public Guid OwnerId { get; set; }

    /// <summary>Set for club-owned rows so the tenancy filter covers them. Null for a person's photo,
    /// the same way AppUser carries no club filter.</summary>
    public Guid? ClubId { get; set; }

    public MediaSurface Surface { get; set; }

    /// <summary>The object key. Unique, because one object is one row.</summary>
    public string Key { get; set; } = string.Empty;

    /// <summary>What the bytes actually are, decided by the magic number at commit and never by the
    /// file name or by what the client claimed.</summary>
    public string ContentType { get; set; } = string.Empty;

    public int Bytes { get; set; }

    /// <summary>Order inside a gallery. Zero for the single-image surfaces.</summary>
    public int SortOrder { get; set; }

    public MediaStatus Status { get; set; } = MediaStatus.Active;

    public Guid CreatedByUserId { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public DateTime? RemovedAt { get; set; }

    public Guid? RemovedByUserId { get; set; }
}
