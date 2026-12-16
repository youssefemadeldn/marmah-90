namespace Marmah90.Services.Abstractions;

/// <summary>A URL the client PUTs one file to, and the key that file will land under.</summary>
public sealed record PresignedUpload(string Url, string Key, DateTime ExpiresAt);

/// <summary>What the bucket says about an object, including its first bytes so the caller can decide
/// the type from the content rather than from a claim.</summary>
public sealed record StoredObject(string? ContentType, long Bytes, byte[] Head);

/// <summary>
/// Object storage behind the media service. Presigned uploads exist so a phone never streams megabytes
/// through the API; StatAsync and the head bytes exist so the commit can check what actually landed.
/// </summary>
public interface IMediaStore
{
    /// <summary>False for the disk store, which has no URL a phone can upload to.</summary>
    bool SupportsDirectUpload { get; }

    string PublicUrl(string key);

    PresignedUpload CreateUpload(string key, string contentType, TimeSpan lifetime);

    Task<StoredObject?> StatAsync(string key, CancellationToken ct = default);

    Task DeleteAsync(string key, CancellationToken ct = default);
}
