using Marmah90.Services.Services.MediaService;
using Marmah90.WebAPI.Extensions;
using Marmah90.WebAPI.Helpers;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Marmah90.WebAPI.Controllers;

/// <summary>The club's own pictures, uploaded by the club's admin. The club comes from the token.</summary>
[Authorize(Policy = Policies.ClubAdmin)]
[Route("api/v{version:apiVersion}/admin/club")]
public class AdminClubMediaController(IMediaService media) : ApiControllerBase
{
    public sealed record PresignRequest(string? ContentType, long Bytes, string? Sha256);
    public sealed record CommitRequest(string Key);

    [HttpPost("logo/presign")]
    public async Task<IActionResult> PresignLogo([FromBody] PresignRequest request, CancellationToken ct)
        => new ResultActionResult<MediaUploadTicketDto>(
            await media.PresignClubLogoAsync(request.ContentType, request.Bytes, request.Sha256, User.GetUserId(), ct));

    /// <summary>Turns the object that landed in the bucket into the club's logo. The bytes decide the
    /// type here, so a client that lied about the content type still cannot publish a non-image.</summary>
    [HttpPost("logo/commit")]
    public async Task<IActionResult> CommitLogo([FromBody] CommitRequest request, CancellationToken ct)
        => new ResultActionResult<MediaAssetDto>(
            await media.CommitClubLogoAsync(request.Key, User.GetUserId(), ct));

    [HttpDelete("logo")]
    public async Task<IActionResult> RemoveLogo(CancellationToken ct)
        => new ResultActionResult(await media.RemoveClubLogoAsync(User.GetUserId(), ct));

    [HttpPost("cover/presign")]
    public async Task<IActionResult> PresignCover([FromBody] PresignRequest request, CancellationToken ct)
        => new ResultActionResult<MediaUploadTicketDto>(
            await media.PresignClubCoverAsync(request.ContentType, request.Bytes, request.Sha256, User.GetUserId(), ct));

    [HttpPost("cover/commit")]
    public async Task<IActionResult> CommitCover([FromBody] CommitRequest request, CancellationToken ct)
        => new ResultActionResult<MediaAssetDto>(
            await media.CommitClubCoverAsync(request.Key, User.GetUserId(), ct));

    [HttpDelete("cover")]
    public async Task<IActionResult> RemoveCover(CancellationToken ct)
        => new ResultActionResult(await media.RemoveClubCoverAsync(User.GetUserId(), ct));

    [HttpPost("gallery/presign")]
    public async Task<IActionResult> PresignGalleryImage([FromBody] PresignRequest request, CancellationToken ct)
        => new ResultActionResult<MediaUploadTicketDto>(
            await media.PresignClubGalleryAsync(request.ContentType, request.Bytes, request.Sha256, User.GetUserId(), ct));

    [HttpPost("gallery/commit")]
    public async Task<IActionResult> CommitGalleryImage([FromBody] CommitRequest request, CancellationToken ct)
        => new ResultActionResult<MediaAssetDto>(
            await media.CommitClubGalleryAsync(request.Key, User.GetUserId(), ct));

    public sealed record OrderRequest(List<Guid> AssetIds);

    [HttpPut("gallery/order")]
    public async Task<IActionResult> ReorderGallery([FromBody] OrderRequest request, CancellationToken ct)
        => new ResultActionResult(await media.ReorderClubGalleryAsync(request.AssetIds ?? [], User.GetUserId(), ct));

    /// <summary>The id is the picture's own, never a club's, so the tenancy filter cannot be steered.</summary>
    [HttpDelete("gallery/{assetId:guid}")]
    public async Task<IActionResult> RemoveGalleryImage(Guid assetId, CancellationToken ct)
        => new ResultActionResult(await media.RemoveClubGalleryAsync(assetId, User.GetUserId(), ct));
}

/// <summary>Your own photo, for a player or a staff account. The route takes no user id, which is the
/// rule that stops anyone setting a picture on someone else's account.</summary>
[Authorize]
[Route("api/v{version:apiVersion}/me/avatar")]
public class MeAvatarController(IMediaService media) : ApiControllerBase
{
    [HttpPost("presign")]
    public async Task<IActionResult> Presign([FromBody] AdminClubMediaController.PresignRequest request, CancellationToken ct)
        => new ResultActionResult<MediaUploadTicketDto>(
            await media.PresignAvatarAsync(request.ContentType, request.Bytes, request.Sha256, User.GetUserId(), ct));

    [HttpPost("commit")]
    public async Task<IActionResult> Commit([FromBody] AdminClubMediaController.CommitRequest request, CancellationToken ct)
        => new ResultActionResult<MediaAssetDto>(
            await media.CommitAvatarAsync(request.Key, User.GetUserId(), ct));

    [HttpDelete]
    public async Task<IActionResult> Remove(CancellationToken ct)
        => new ResultActionResult(await media.RemoveAvatarAsync(User.GetUserId(), ct));
}
