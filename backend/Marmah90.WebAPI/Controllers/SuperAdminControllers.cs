using Marmah90.Services.Services.SuperAdminService;
using Marmah90.Services.Services.SuperAdminService.Dtos;
using Marmah90.WebAPI.Extensions;
using Marmah90.WebAPI.Helpers;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Marmah90.WebAPI.Controllers;

// The platform's own surface. Every route is SuperAdmin, every write is audit logged, and the
// club context is cross-tenant for these requests because a super admin acts across clubs.

[Authorize(Policy = Policies.SuperAdmin)]
[Route("api/v{version:apiVersion}/super-admin/clubs")]
public class SuperAdminClubsController(ISuperAdminService service) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List([FromQuery] string? status, [FromQuery] string? city)
        => new ResultActionResult<IReadOnlyList<SuperAdminClubDto>>(await service.ListClubsAsync(status, city));

    [HttpGet("{id:guid}")]
    public async Task<IActionResult> Get(Guid id)
        => new ResultActionResult<SuperAdminClubDto>(await service.GetClubAsync(id));

    [HttpGet("/api/v{version:apiVersion}/super-admin/metrics")]
    public async Task<IActionResult> Metrics()
        => new ResultActionResult<SuperAdminMetricsDto>(await service.GetMetricsAsync());

    [HttpPost]
    public async Task<IActionResult> Create(CreateClubDto dto)
        => new ResultActionResult<SuperAdminClubDto>(await service.CreateClubAsync(dto, User.GetUserId()));

    /// <summary>Multipart upload of a club's logo. The bytes decide the type, never the file name.</summary>
    [HttpPost("{id:guid}/logo")]
    [RequestSizeLimit(SuperAdminService.MaxLogoBytes + 4096)]
    public async Task<IActionResult> UploadLogo(Guid id, IFormFile file, CancellationToken ct)
    {
        if (file is null || file.Length == 0)
            return BadRequest();
        await using var stream = file.OpenReadStream();
        return new ResultActionResult<SuperAdminClubDto>(
            await service.SetLogoAsync(id, stream, file.ContentType, User.GetUserId(), ct));
    }

    [HttpPut("{id:guid}")]
    public async Task<IActionResult> Update(Guid id, UpdateClubBySuperAdminDto dto)
        => new ResultActionResult<SuperAdminClubDto>(await service.UpdateClubAsync(id, dto, User.GetUserId()));

    /// <summary>The club's pictures with their state: logo, cover, gallery, and what has been taken down.</summary>
    [HttpGet("{id:guid}/media")]
    public async Task<IActionResult> Media(Guid id)
        => new ResultActionResult<IReadOnlyList<SuperAdminMediaDto>>(await service.ListMediaAsync(id));

    /// <summary>Takes one picture down. It takes the picture's own id: a gallery has many of one surface.</summary>
    [HttpDelete("{id:guid}/media/{assetId:guid}")]
    public async Task<IActionResult> TakeDown(Guid id, Guid assetId, CancellationToken ct)
        => new ResultActionResult(await service.TakeDownAsync(id, assetId, User.GetUserId(), ct));
}

[Authorize(Policy = Policies.SuperAdmin)]
[Route("api/v{version:apiVersion}/super-admin/club-requests")]
public class SuperAdminClubRequestsController(ISuperAdminService service) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List()
        => new ResultActionResult<IReadOnlyList<SuperAdminClubDto>>(await service.ListRequestsAsync());

    [HttpPost("{id:guid}/approve")]
    public async Task<IActionResult> Approve(Guid id)
        => new ResultActionResult<SuperAdminClubDto>(await service.ApproveRequestAsync(id, User.GetUserId()));

    [HttpPost("{id:guid}/reject")]
    public async Task<IActionResult> Reject(Guid id, RejectClubRequestDto dto)
        => new ResultActionResult<SuperAdminClubDto>(await service.RejectRequestAsync(id, dto, User.GetUserId()));
}

[Authorize(Policy = Policies.SuperAdmin)]
[Route("api/v{version:apiVersion}/super-admin/club-admins")]
public class SuperAdminAdminsController(ISuperAdminService service) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List([FromQuery] Guid clubId)
        => new ResultActionResult<IReadOnlyList<ClubAdminDto>>(await service.ListAdminsAsync(clubId));

    [HttpPost]
    public async Task<IActionResult> Create(CreateClubAdminDto dto)
        => new ResultActionResult<ClubAdminDto>(await service.CreateAdminAsync(dto, User.GetUserId()));
}
