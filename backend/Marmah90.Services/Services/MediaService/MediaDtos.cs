namespace Marmah90.Services.Services.MediaService;

/// <summary>What the client needs to upload one file, and the key it will land under.</summary>
public sealed record MediaUploadTicketDto(string UploadUrl, string Key, DateTime ExpiresAt, int MaxBytes);

/// <summary>What a committed picture is, in the shape a screen draws.</summary>
public sealed record MediaAssetDto(Guid Id, string Url, string Surface, string ContentType, int Bytes, int SortOrder);
