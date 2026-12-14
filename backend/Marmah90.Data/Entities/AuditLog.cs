namespace Marmah90.Data.Entities;

/// <summary>
/// One super-admin write, recorded with who did it, which club it touched and what changed.
/// These are the operations that can expose or corrupt a tenant, so they are written even
/// though nothing reads them until the portal exists in phase D.
///
/// No foreign key to Clubs: an audit row has to outlive the club it describes.
/// </summary>
public class AuditLog
{
    public Guid Id { get; set; }

    /// <summary>The super admin who acted. Null once that user is deleted.</summary>
    public Guid? ActorUserId { get; set; }

    public Guid? ClubId { get; set; }

    public string Action { get; set; } = string.Empty;

    /// <summary>What changed, as JSON. Never contains a password or a token.</summary>
    public string Payload { get; set; } = "{}";

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
