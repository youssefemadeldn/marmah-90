namespace Marmah90.Services.Abstractions;

public interface IEmailSender
{
    Task SendPasswordResetAsync(string toEmail, string fullName, string resetLink, bool arabic, CancellationToken ct = default);

    /// <summary>The first password of a club admin provisioned by a super admin.</summary>
    Task SendTemporaryPasswordAsync(string toEmail, string fullName, string clubName, string temporaryPassword,
        CancellationToken ct = default);
}

/// <summary>Invalid = tokens FCM says are unregistered (safe to delete). Failed = every device that did not get the push.</summary>
public sealed record PushResult(IReadOnlyList<string> Invalid, int Failed)
{
    public static readonly PushResult Empty = new([], 0);
}

public interface IPushSender
{
    Task<PushResult> SendAsync(IReadOnlyCollection<string> fcmTokens, string title, string body,
        IReadOnlyDictionary<string, string> data, CancellationToken ct = default);

    /// <summary>Silent data-only message to every app subscribed to a topic (e.g. slots-&lt;clubId&gt;-2026-12-03).</summary>
    Task SendToTopicAsync(string topic, IReadOnlyDictionary<string, string> data, CancellationToken ct = default);

}

public interface IJwtTokenService
{
    string CreateAccessToken(Marmah90.Data.Entities.AppUser user);
    int RefreshTokenDays { get; }
}

public interface IClock
{
    DateTime UtcNow { get; }
}

/// <summary>
/// Live "this day changed" broadcast to connected apps (SignalR in the WebAPI host,
/// no-op elsewhere). Payload-free by design: apps re-pull the day over REST, which
/// stays the single source of truth.
/// </summary>
public interface ISlotLiveBroadcaster
{
    Task BroadcastAsync(Guid clubId, DateOnly businessDate, CancellationToken ct = default);
}

/// <summary>Where a club's logo lives. Two implementations: the disk, which this project started
/// on, and an S3-compatible bucket. Nothing that calls this knows which one it got.</summary>
public interface IClubLogoStore
{
    /// <summary>Stores the bytes and answers the URL the apps load: a path like /media/clubs/x.png
    /// on disk, an absolute URL in a bucket.</summary>
    Task<string> SaveAsync(Guid clubId, Stream content, string extension, CancellationToken ct = default);

    /// <summary>The directory the store writes to, so the host can serve it. Only meaningful on disk.</summary>
    string Root();

    /// <summary>Where local files are served from, or null when the store keeps nothing on this
    /// machine. The host mounts its static route only when this is not null.</summary>
    string? LocalRoot { get; }
}
