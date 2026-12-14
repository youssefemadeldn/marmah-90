using Marmah90.Services.Services.ClubService;
using Marmah90.Services.Services.ClubService.Dtos;
using Marmah90.WebAPI.Extensions;
using Marmah90.WebAPI.Helpers;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Marmah90.WebAPI.Controllers;

// Register Your Club. Anonymous by design, and rate limited with the same limiter as the auth
// endpoints, because it is the one write anyone on the internet can make.
[AllowAnonymous]
[EnableRateLimiting(RateLimitingExtension.AuthPolicy)]
[Route("api/v{version:apiVersion}/club-requests")]
public class ClubRequestsController(IClubService clubService) : ApiControllerBase
{
    [HttpPost]
    public async Task<IActionResult> Create(CreateClubRequestDto dto)
        => new ResultActionResult<ClubRequestResultDto>(await clubService.SubmitRequestAsync(dto));
}
