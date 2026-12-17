using System.Security.Cryptography;
using Marmah90.Data.Entities;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.MediaService;

/// <summary>
/// The media rules in one place: who may upload what, how big, how often, and what has to be true of
/// the bytes before a row is written. Uploads go straight from the client to the bucket; the commit
/// call is what turns an object into a published picture.
/// </summary>
public class MediaService(
    IUnitOfWork unitOfWork,
    IClubContext clubContext,
    IMediaStore mediaStore,
    IClock clock,
    ILogger<MediaService> logger) : IMediaService
{
    /// <summary>The extensions a picture may have, decided by the bytes and never by the file name.</summary>
    private static readonly (string Extension, string ContentType, byte[] Magic)[] Signatures =
    [
        (".png", "image/png", [0x89, 0x50, 0x4E, 0x47]),
        (".jpg", "image/jpeg", [0xFF, 0xD8, 0xFF]),
        (".webp", "image/webp", "RIFF"u8.ToArray()),
    ];

    private static readonly TimeSpan UploadLifetime = TimeSpan.FromMinutes(10);

    // The caps he set, doubled from the first proposal: a logo, a cover or gallery image, a photo.
    public const long MaxLogoBytes = 4L * 1024 * 1024;
    public const long MaxCoverBytes = 16L * 1024 * 1024;
    public const long MaxAvatarBytes = 8L * 1024 * 1024;
    public const long MaxClubTotalBytes = 80L * 1024 * 1024;
    public const int MaxGalleryImages = 12;
    public const int MaxUploadsPerHour = 20;

    /// <summary>How long a taken-down picture stays in the bucket after its row says Removed. The window
    /// exists so a removal made by mistake can be undone: the object is still there and the row can be
    /// put back. A job deletes the object when the window has passed.</summary>
    public const int GracePeriodDays = 30;

    public Task<ServiceResult<MediaUploadTicketDto>> PresignClubLogoAsync(
        string? contentType, long bytes, string? sha256, Guid actorId, CancellationToken ct = default)
        => PresignAsync(MediaSurface.ClubLogo, contentType, bytes, sha256, actorId, ct);

    public Task<ServiceResult<MediaUploadTicketDto>> PresignClubCoverAsync(
        string? contentType, long bytes, string? sha256, Guid actorId, CancellationToken ct = default)
        => PresignAsync(MediaSurface.ClubCover, contentType, bytes, sha256, actorId, ct);

    public Task<ServiceResult<MediaUploadTicketDto>> PresignClubGalleryAsync(
        string? contentType, long bytes, string? sha256, Guid actorId, CancellationToken ct = default)
        => PresignAsync(MediaSurface.ClubGallery, contentType, bytes, sha256, actorId, ct);

    public Task<ServiceResult<MediaUploadTicketDto>> PresignAvatarAsync(
        string? contentType, long bytes, string? sha256, Guid userId, CancellationToken ct = default)
        => PresignAsync(MediaSurface.UserAvatar, contentType, bytes, sha256, userId, ct);

    private async Task<ServiceResult<MediaUploadTicketDto>> PresignAsync(
        MediaSurface surface, string? contentType, long bytes, string? sha256, Guid actorId, CancellationToken ct)
    {
        if (!mediaStore.SupportsDirectUpload)
            return ServiceResult<MediaUploadTicketDto>.Fail(
                "Direct upload is not available on this deployment.", ErrorCodes.MediaDirectUploadUnavailable, 503);

        var normalised = Normalise(contentType);
        if (normalised is null)
            return ServiceResult<MediaUploadTicketDto>.Fail(
                "Only PNG, JPEG and WebP pictures are accepted.", ErrorCodes.MediaUnsupportedType, 422);

        var cap = CapFor(surface);
        if (bytes <= 0 || bytes > cap)
            return ServiceResult<MediaUploadTicketDto>.Fail(
                $"A picture of this kind must be between 1 byte and {cap / (1024 * 1024)} MB.",
                ErrorCodes.MediaTooLarge, 422);

        // The key carries the hash of the bytes so the same picture is one object and a replaced one
        // gets a new name. The client already computed it to compress the file, so it sends it.
        if (sha256 is null || sha256.Length != 64 || !sha256.All(Uri.IsHexDigit))
            return ServiceResult<MediaUploadTicketDto>.Fail(
                "The upload needs the SHA-256 of the file, as 64 hex characters.", ErrorCodes.ValidationFailed, 422);

        var owner = await ResolveOwnerAsync(surface, actorId, ct);
        if (owner.Error is not null) return ServiceResult<MediaUploadTicketDto>.Fail(owner.Error, ErrorCodes.ValidationFailed, owner.Status);

        var rate = await RateLimitAsync(actorId, ct);
        if (rate is not null) return ServiceResult<MediaUploadTicketDto>.Fail(rate, ErrorCodes.MediaRateLimited, 429);

        if (owner.ClubId is { } clubId)
        {
            var quota = await ClubQuotaAsync(clubId, surface, bytes, ct);
            if (quota is not null) return ServiceResult<MediaUploadTicketDto>.Fail(quota, ErrorCodes.MediaQuotaExceeded, 422);
        }

        var key = KeyFor(surface, owner.OwnerId, sha256[..16].ToLowerInvariant(), normalised.Value.Extension);
        var ticket = mediaStore.CreateUpload(key, normalised.Value.ContentType, UploadLifetime);
        return ServiceResult<MediaUploadTicketDto>.Ok(
            new MediaUploadTicketDto(ticket.Url, ticket.Key, ticket.ExpiresAt, (int)cap), "Upload ticket created");
    }

    public async Task<ServiceResult<MediaAssetDto>> CommitClubLogoAsync(string key, Guid actorId, CancellationToken ct = default)
    {
        var clubId = clubContext.ClubId;
        if (clubId == Guid.Empty) return ServiceResult<MediaAssetDto>.Forbidden("No club on this request.", ErrorCodes.ValidationFailed);
        var committed = await CommitAsync(MediaSurface.ClubLogo, key, clubId, clubId, actorId, ct);
        if (!committed.Success) return committed;

        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(clubId);
        if (club is null) return ServiceResult<MediaAssetDto>.NotFound("Club not found.", ErrorCodes.NotFound);
        club.LogoUrl = committed.Data!.Url;
        club.UpdatedAt = clock.UtcNow;
        await unitOfWork.SaveChangesAsync();
        await AuditAsync(actorId, clubId, "club.logo.changed", new { Url = club.LogoUrl });
        await unitOfWork.SaveChangesAsync();
        return committed;
    }

    public async Task<ServiceResult> RemoveClubLogoAsync(Guid actorId, CancellationToken ct = default)
    {
        var clubId = clubContext.ClubId;
        if (clubId == Guid.Empty) return ServiceResult.Forbidden("No club on this request.", ErrorCodes.ValidationFailed);
        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(clubId);
        if (club is null) return ServiceResult.NotFound("Club not found.", ErrorCodes.NotFound);

        await RemoveAsync(MediaSurface.ClubLogo, clubId, clubId, actorId, ct);
        club.LogoUrl = null;
        club.UpdatedAt = clock.UtcNow;
        await unitOfWork.SaveChangesAsync();
        await AuditAsync(actorId, clubId, "club.logo.removed", new { });
        await unitOfWork.SaveChangesAsync();
        return ServiceResult.Ok("Logo removed");
    }

    public async Task<ServiceResult<MediaAssetDto>> CommitClubCoverAsync(string key, Guid actorId, CancellationToken ct = default)
    {
        var clubId = clubContext.ClubId;
        if (clubId == Guid.Empty) return ServiceResult<MediaAssetDto>.Forbidden("No club on this request.", ErrorCodes.ValidationFailed);
        var committed = await CommitAsync(MediaSurface.ClubCover, key, clubId, clubId, actorId, ct);
        if (!committed.Success) return committed;

        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(clubId);
        if (club is null) return ServiceResult<MediaAssetDto>.NotFound("Club not found.", ErrorCodes.NotFound);
        club.CoverUrl = committed.Data!.Url;
        club.UpdatedAt = clock.UtcNow;
        await unitOfWork.SaveChangesAsync();
        await AuditAsync(actorId, clubId, "club.cover.changed", new { Url = club.CoverUrl });
        await unitOfWork.SaveChangesAsync();
        return committed;
    }

    public async Task<ServiceResult> RemoveClubCoverAsync(Guid actorId, CancellationToken ct = default)
    {
        var clubId = clubContext.ClubId;
        if (clubId == Guid.Empty) return ServiceResult.Forbidden("No club on this request.", ErrorCodes.ValidationFailed);
        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(clubId);
        if (club is null) return ServiceResult.NotFound("Club not found.", ErrorCodes.NotFound);

        await RemoveAsync(MediaSurface.ClubCover, clubId, clubId, actorId, ct);
        club.CoverUrl = null;
        club.UpdatedAt = clock.UtcNow;
        await unitOfWork.SaveChangesAsync();
        await AuditAsync(actorId, clubId, "club.cover.removed", new { });
        await unitOfWork.SaveChangesAsync();
        return ServiceResult.Ok("Cover removed");
    }

    public async Task<ServiceResult<MediaAssetDto>> CommitClubGalleryAsync(string key, Guid actorId, CancellationToken ct = default)
    {
        var clubId = clubContext.ClubId;
        if (clubId == Guid.Empty) return ServiceResult<MediaAssetDto>.Forbidden("No club on this request.", ErrorCodes.ValidationFailed);
        return await CommitAsync(MediaSurface.ClubGallery, key, clubId, clubId, actorId, ct);
    }

    /// <summary>Removes one gallery picture. The route takes the asset's id and the club comes from the
    /// token, so an admin can only ever remove a picture of its own club.</summary>
    public async Task<ServiceResult> RemoveClubGalleryAsync(Guid assetId, Guid actorId, CancellationToken ct = default)
    {
        var clubId = clubContext.ClubId;
        if (clubId == Guid.Empty) return ServiceResult.Forbidden("No club on this request.", ErrorCodes.ValidationFailed);

        var repo = unitOfWork.Repository<MediaAsset, Guid>();
        var asset = await repo.GetByIdAsync(assetId);
        if (asset is null || asset.ClubId != clubId || asset.Surface != MediaSurface.ClubGallery || asset.Status != MediaStatus.Active)
            return ServiceResult.NotFound("Picture not found.", ErrorCodes.NotFound);

        asset.Status = MediaStatus.Removed;
        asset.RemovedAt = clock.UtcNow;
        asset.RemovedByUserId = actorId;
        await unitOfWork.SaveChangesAsync();
        await AuditAsync(actorId, clubId, "club.gallery.removed", new { asset.Key });
        await unitOfWork.SaveChangesAsync();
        return ServiceResult.Ok("Picture removed");
    }

    /// <summary>The order the admin dragged. Every id has to be a live gallery picture of this club, and the
    /// list has to name all of them: a partial order would leave two pictures claiming the same place.</summary>
    public async Task<ServiceResult> ReorderClubGalleryAsync(IReadOnlyList<Guid> assetIds, Guid actorId, CancellationToken ct = default)
    {
        var clubId = clubContext.ClubId;
        if (clubId == Guid.Empty) return ServiceResult.Forbidden("No club on this request.", ErrorCodes.ValidationFailed);

        var repo = unitOfWork.Repository<MediaAsset, Guid>();
        var active = (await repo.ListAllAsync())
            .Where(a => a.ClubId == clubId && a.Surface == MediaSurface.ClubGallery && a.Status == MediaStatus.Active)
            .ToList();

        if (assetIds.Count != active.Count || assetIds.Distinct().Count() != assetIds.Count)
            return ServiceResult.Fail("Send every gallery picture once, in the order you want.", ErrorCodes.ValidationFailed, 422);

        if (assetIds.Any(id => active.All(a => a.Id != id)))
            return ServiceResult.Fail("That list names a picture this club does not have.", ErrorCodes.ValidationFailed, 422);

        for (var i = 0; i < assetIds.Count; i++)
        {
            var asset = await repo.GetByIdAsync(assetIds[i]);
            if (asset is null) continue;
            asset.SortOrder = i + 1;
        }

        await unitOfWork.SaveChangesAsync();
        await AuditAsync(actorId, clubId, "club.gallery.reordered", new { Count = assetIds.Count });
        await unitOfWork.SaveChangesAsync();
        return ServiceResult.Ok("Gallery order saved");
    }

    public async Task<ServiceResult<MediaAssetDto>> CommitAvatarAsync(string key, Guid userId, CancellationToken ct = default)
    {
        var committed = await CommitAsync(MediaSurface.UserAvatar, key, userId, null, userId, ct);
        if (!committed.Success) return committed;

        var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdAsync(userId);
        if (user is null) return ServiceResult<MediaAssetDto>.NotFound("Account not found.", ErrorCodes.NotFound);
        user.AvatarUrl = committed.Data!.Url;
        await unitOfWork.SaveChangesAsync();
        await AuditAsync(userId, null, "user.avatar.changed", new { Url = user.AvatarUrl });
        await unitOfWork.SaveChangesAsync();
        return committed;
    }

    public async Task<ServiceResult> RemoveAvatarAsync(Guid userId, CancellationToken ct = default)
    {
        var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdAsync(userId);
        if (user is null) return ServiceResult.NotFound("Account not found.", ErrorCodes.NotFound);

        await RemoveAsync(MediaSurface.UserAvatar, userId, null, userId, ct);
        user.AvatarUrl = null;
        await unitOfWork.SaveChangesAsync();
        await AuditAsync(userId, null, "user.avatar.removed", new { });
        await unitOfWork.SaveChangesAsync();
        return ServiceResult.Ok("Photo removed");
    }

    /// <summary>
    /// The end of the grace period: a picture whose row says Removed and whose RemovedAt is older than the
    /// window loses its object and then its row. The object goes first, so a store that refuses leaves the
    /// row in place for the next cycle rather than a row pointing at nothing. Called by a job.
    /// </summary>
    public async Task<int> PurgeRemovedAsync(CancellationToken ct = default)
    {
        var cutoff = clock.UtcNow.AddDays(-GracePeriodDays);
        var repo = unitOfWork.Repository<MediaAsset, Guid>();
        var due = (await repo.ListAllAsync())
            .Where(a => a.Status == MediaStatus.Removed && a.RemovedAt is not null && a.RemovedAt <= cutoff)
            .ToList();
        if (due.Count == 0) return 0;

        var purged = 0;
        foreach (var stale in due)
        {
            // Through the tracked set, the same way RemoveAsync does it: the list above is AsNoTracking.
            var asset = await repo.GetByIdAsync(stale.Id);
            if (asset is null) continue;
            try
            {
                await mediaStore.DeleteAsync(asset.Key, ct);
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "Grace period could not delete {Key}; the row stays for the next cycle", asset.Key);
                continue;
            }
            repo.Delete(asset);
            purged++;
        }

        if (purged > 0) await unitOfWork.SaveChangesAsync();
        logger.LogInformation("Grace period deleted {Purged} taken-down pictures", purged);
        return purged;
    }

    /// <summary>
    /// The call that keeps the check honest. The key has to be one this owner could have been given,
    /// the object has to exist, and the bytes have to be a picture. Only then is a row written.
    /// </summary>
    private async Task<ServiceResult<MediaAssetDto>> CommitAsync(
        MediaSurface surface, string key, Guid ownerId, Guid? clubId, Guid actorId, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(key) || !key.StartsWith(PrefixFor(surface, ownerId), StringComparison.Ordinal))
            return ServiceResult<MediaAssetDto>.Fail(
                "That upload does not belong to this account.", ErrorCodes.MediaKeyNotOwned, 403);

        var stored = await mediaStore.StatAsync(key, ct);
        if (stored is null)
            return ServiceResult<MediaAssetDto>.Fail("Nothing was uploaded to that key.", ErrorCodes.NotFound, 404);

        if (stored.Bytes <= 0 || stored.Bytes > CapFor(surface))
            return ServiceResult<MediaAssetDto>.Fail(
                "The uploaded picture is not the size it claimed to be.", ErrorCodes.MediaTooLarge, 422);

        // The type is what the bytes say, never what the client or the bucket says.
        var signature = Signatures.FirstOrDefault(s => stored.Head.Length >= s.Magic.Length && stored.Head.AsSpan(0, s.Magic.Length).SequenceEqual(s.Magic));
        if (signature.ContentType is null)
        {
            await mediaStore.DeleteAsync(key, ct);
            return ServiceResult<MediaAssetDto>.Fail(
                "The uploaded file is not a PNG, JPEG or WebP picture.", ErrorCodes.MediaUnsupportedType, 422);
        }

        // The same picture uploaded again lands on the same key, because the key carries the hash of
        // the bytes. Reuse the row rather than insert a second one: the key is unique, and a club admin
        // pressing upload twice with the same crop is not an error.
        var existing = (await unitOfWork.Repository<MediaAsset, Guid>().ListAllAsync())
            .FirstOrDefault(a => a.Key == key && a.Status == MediaStatus.Active);
        if (existing is not null)
            return ServiceResult<MediaAssetDto>.Ok(new MediaAssetDto(
                existing.Id, mediaStore.PublicUrl(key), surface.ToString(), existing.ContentType, existing.Bytes, existing.SortOrder),
                "Picture already saved");

        // A picture that was removed and then uploaded again lands on the same key, because the key is the
        // hash of the bytes, and the key is unique across every row, removed ones included. Inserting a second
        // row broke that index and the club admin got a server error for re-uploading a picture they had
        // removed themselves. The removed row is put back instead: the object never left the bucket during the
        // grace period, and putting it back is what the grace period is for.
        var removed = (await unitOfWork.Repository<MediaAsset, Guid>().ListAllAsync())
            .FirstOrDefault(a => a.Key == key && a.Status == MediaStatus.Removed
                                 && a.Surface == surface && a.OwnerId == ownerId);
        if (removed is not null)
        {
            var back = await unitOfWork.Repository<MediaAsset, Guid>().GetByIdAsync(removed.Id);
            if (back is not null)
            {
                back.Status = MediaStatus.Active;
                back.RemovedAt = null;
                back.RemovedByUserId = null;
                await unitOfWork.SaveChangesAsync();
                logger.LogInformation("Media {Surface} restored for {OwnerId} at {Key}", surface, ownerId, key);
                return ServiceResult<MediaAssetDto>.Ok(new MediaAssetDto(
                    back.Id, mediaStore.PublicUrl(key), surface.ToString(), back.ContentType, back.Bytes, back.SortOrder),
                    "Picture saved");
            }
        }

        var asset = new MediaAsset
        {
            Id = Guid.NewGuid(),
            OwnerType = surface == MediaSurface.UserAvatar ? MediaOwnerType.User : MediaOwnerType.Club,
            OwnerId = ownerId,
            ClubId = clubId,
            Surface = surface,
            Key = key,
            ContentType = signature.ContentType,
            Bytes = (int)stored.Bytes,
            CreatedByUserId = actorId,
            CreatedAt = clock.UtcNow,
            // The gallery is a sequence, so a new picture goes last. The single surfaces keep zero.
            SortOrder = surface == MediaSurface.ClubGallery ? await NextGalleryOrderAsync(ownerId, ct) : 0,
        };
        await unitOfWork.Repository<MediaAsset, Guid>().AddAsync(asset);
        await unitOfWork.SaveChangesAsync();

        logger.LogInformation("Media {Surface} committed for {OwnerId} at {Key} ({Bytes} bytes)",
            surface, ownerId, key, stored.Bytes);

        return ServiceResult<MediaAssetDto>.Ok(new MediaAssetDto(
            asset.Id, mediaStore.PublicUrl(key), surface.ToString(), asset.ContentType, asset.Bytes, asset.SortOrder),
            "Picture saved");
    }

    private async Task<int> NextGalleryOrderAsync(Guid clubId, CancellationToken ct)
    {
        var rows = (await unitOfWork.Repository<MediaAsset, Guid>().ListAllAsync())
            .Where(a => a.ClubId == clubId && a.Surface == MediaSurface.ClubGallery && a.Status == MediaStatus.Active)
            .ToList();
        return rows.Count == 0 ? 1 : rows.Max(a => a.SortOrder) + 1;
    }

    private async Task RemoveAsync(MediaSurface surface, Guid ownerId, Guid? clubId, Guid actorId, CancellationToken ct)
    {
        var repo = unitOfWork.Repository<MediaAsset, Guid>();
        var active = (await repo.ListAllAsync())
            .Where(a => a.OwnerType == (surface == MediaSurface.UserAvatar ? MediaOwnerType.User : MediaOwnerType.Club))
            .Where(a => a.OwnerId == ownerId && a.Surface == surface && a.Status == MediaStatus.Active)
            .ToList();

        foreach (var stale in active)
        {
            // Loaded again through the tracked set: the list above is AsNoTracking, and the row may already
            // be tracked in this scope by the commit that created it. Attaching a second copy of the same
            // key threw "another instance with the same key value is already being tracked" - the logo and
            // the photo had the same latent bug, and the cover test is what found it.
            var asset = await repo.GetByIdAsync(stale.Id);
            if (asset is null) continue;
            asset.Status = MediaStatus.Removed;
            asset.RemovedAt = clock.UtcNow;
            asset.RemovedByUserId = actorId;
            // The object stays for the grace period; a job deletes it after 30 days. Deleting here
            // would make "put it back" impossible.
        }
        await unitOfWork.SaveChangesAsync();
    }

    private async Task<(Guid OwnerId, Guid? ClubId, string? Error, int Status)> ResolveOwnerAsync(
        MediaSurface surface, Guid actorId, CancellationToken ct)
    {
        if (surface == MediaSurface.UserAvatar)
            return (actorId, null, null, 200);

        var clubId = clubContext.ClubId;
        if (clubId == Guid.Empty) return (Guid.Empty, null, "No club on this request.", 403);
        return (clubId, clubId, null, 200);
    }

    private async Task<string?> RateLimitAsync(Guid actorId, CancellationToken ct)
    {
        var since = clock.UtcNow.AddHours(-1);
        var recent = (await unitOfWork.Repository<MediaAsset, Guid>().ListAllAsync())
            .Count(a => a.CreatedByUserId == actorId && a.CreatedAt >= since);
        return recent >= MaxUploadsPerHour
            ? $"That is {MaxUploadsPerHour} uploads in the last hour. Try again later."
            : null;
    }

    private async Task<string?> ClubQuotaAsync(Guid clubId, MediaSurface surface, long incoming, CancellationToken ct)
    {
        var rows = (await unitOfWork.Repository<MediaAsset, Guid>().ListAllAsync())
            .Where(a => a.OwnerType == MediaOwnerType.Club && a.OwnerId == clubId && a.Status == MediaStatus.Active)
            .ToList();

        var total = rows.Sum(a => (long)a.Bytes);
        if (total + incoming > MaxClubTotalBytes)
            return $"This club has reached its {MaxClubTotalBytes / (1024 * 1024)} MB of pictures. Remove one first.";

        if (surface == MediaSurface.ClubGallery && rows.Count(a => a.Surface == MediaSurface.ClubGallery) >= MaxGalleryImages)
            return $"A club may hold {MaxGalleryImages} gallery pictures.";

        return null;
    }

    private static (string Extension, string ContentType)? Normalise(string? contentType) => contentType?.Split(';')[0].Trim().ToLowerInvariant() switch
    {
        "image/png" => (".png", "image/png"),
        "image/jpeg" or "image/jpg" => (".jpg", "image/jpeg"),
        "image/webp" => (".webp", "image/webp"),
        _ => null,
    };

    private static long CapFor(MediaSurface surface) => surface switch
    {
        MediaSurface.ClubLogo => MaxLogoBytes,
        MediaSurface.UserAvatar => MaxAvatarBytes,
        _ => MaxCoverBytes,
    };

    private static string PrefixFor(MediaSurface surface, Guid ownerId) => surface switch
    {
        MediaSurface.ClubLogo => $"clubs/{ownerId:N}-",
        MediaSurface.ClubCover => $"clubs/{ownerId:N}-cover-",
        MediaSurface.ClubGallery => $"clubs/{ownerId:N}-gallery-",
        _ => $"users/{ownerId:N}-avatar-",
    };

    private static string KeyFor(MediaSurface surface, Guid ownerId, string hash16, string extension) => surface switch
    {
        MediaSurface.ClubLogo => $"clubs/{ownerId:N}-{hash16}{extension}",
        MediaSurface.ClubCover => $"clubs/{ownerId:N}-cover-{hash16}{extension}",
        MediaSurface.ClubGallery => $"clubs/{ownerId:N}-gallery-{hash16}{extension}",
        _ => $"users/{ownerId:N}-avatar-{hash16}{extension}",
    };

    private async Task AuditAsync(Guid actorId, Guid? clubId, string action, object payload)
        => await unitOfWork.Repository<AuditLog, Guid>().AddAsync(new AuditLog
        {
            Id = Guid.NewGuid(),
            ActorUserId = actorId,
            ClubId = clubId,
            Action = action,
            Payload = System.Text.Json.JsonSerializer.Serialize(payload),
            CreatedAt = clock.UtcNow,
        });
}
