using Marmah90.Services.Helper;

namespace Marmah90.Services.Services.MediaService;

public interface IMediaService
{
    Task<ServiceResult<MediaUploadTicketDto>> PresignClubLogoAsync(string? contentType, long bytes, string? sha256, Guid actorId, CancellationToken ct = default);
    Task<ServiceResult<MediaAssetDto>> CommitClubLogoAsync(string key, Guid actorId, CancellationToken ct = default);
    Task<ServiceResult<MediaUploadTicketDto>> PresignClubCoverAsync(string? contentType, long bytes, string? sha256, Guid actorId, CancellationToken ct = default);
    Task<ServiceResult<MediaAssetDto>> CommitClubCoverAsync(string key, Guid actorId, CancellationToken ct = default);
    Task<ServiceResult> RemoveClubCoverAsync(Guid actorId, CancellationToken ct = default);

    Task<ServiceResult<MediaUploadTicketDto>> PresignClubGalleryAsync(string? contentType, long bytes, string? sha256, Guid actorId, CancellationToken ct = default);
    Task<ServiceResult<MediaAssetDto>> CommitClubGalleryAsync(string key, Guid actorId, CancellationToken ct = default);
    Task<ServiceResult> RemoveClubGalleryAsync(Guid assetId, Guid actorId, CancellationToken ct = default);
    Task<ServiceResult> ReorderClubGalleryAsync(IReadOnlyList<Guid> assetIds, Guid actorId, CancellationToken ct = default);
    Task<ServiceResult> RemoveClubLogoAsync(Guid actorId, CancellationToken ct = default);

    Task<ServiceResult<MediaUploadTicketDto>> PresignAvatarAsync(string? contentType, long bytes, string? sha256, Guid userId, CancellationToken ct = default);
    Task<ServiceResult<MediaAssetDto>> CommitAvatarAsync(string key, Guid userId, CancellationToken ct = default);
    Task<ServiceResult> RemoveAvatarAsync(Guid userId, CancellationToken ct = default);

    /// <summary>Deletes the objects of pictures taken down more than the grace period ago, and their rows.
    /// Returns how many objects went. Run by a job, never by a request.</summary>
    Task<int> PurgeRemovedAsync(CancellationToken ct = default);
}
