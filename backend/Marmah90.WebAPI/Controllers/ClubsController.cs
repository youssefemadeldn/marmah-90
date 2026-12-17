using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Services.Helper;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Services.ClubService.Dtos;
using Marmah90.Services.Services.SlotService;
using Marmah90.Services.Services.SlotService.Dtos;
using Marmah90.WebAPI.Helpers;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Marmah90.WebAPI.Controllers;

/// <summary>The marketplace: the clubs a player can book at, and their slots.</summary>
[Authorize]
[Route("api/v{version:apiVersion}/clubs")]
public class ClubsController(
    IUnitOfWork unitOfWork,
    IClubContext clubContext,
    ISlotService slotService,
    MediaUrlResolver mediaUrlResolver) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List()
    {
        var clubs = await unitOfWork.Repository<Club, Guid>().ListAllAsync();
        var active = clubs
            .Where(c => c.Status == ClubStatus.ACTIVE)
            .OrderBy(c => c.Name)
            .Select(c => new ClubCardDto
            {
                Id = c.Id,
                Name = c.Name,
                NameAr = c.NameAr,
                LogoUrl = mediaUrlResolver.Resolve(c.LogoUrl),
                CoverUrl = mediaUrlResolver.Resolve(c.CoverUrl),
                Description = c.Description,
                City = c.City,
            })
            .ToList();
        return new ResultActionResult<IReadOnlyList<ClubCardDto>>(
            ServiceResult<IReadOnlyList<ClubCardDto>>.Ok(active));
    }

    [HttpGet("{clubId:guid}")]
    public async Task<IActionResult> Get(Guid clubId)
    {
        var club = await ActiveClubAsync(clubId);
        if (club is null)
            return new ResultActionResult<ClubCardDto>(
                ServiceResult<ClubCardDto>.Fail("NOT_FOUND", "NOT_FOUND", 404));

        return new ResultActionResult<ClubCardDto>(ServiceResult<ClubCardDto>.Ok(new ClubCardDto
        {
            Id = club.Id,
            Name = club.Name,
            NameAr = club.NameAr,
            LogoUrl = mediaUrlResolver.Resolve(club.LogoUrl),
            CoverUrl = mediaUrlResolver.Resolve(club.CoverUrl),
            Description = club.Description,
            City = club.City,
        }));
    }

    [HttpGet("{clubId:guid}/slots")]
    public async Task<IActionResult> Slots(Guid clubId, [FromQuery] DateOnly date)
    {
        if (await ActiveClubAsync(clubId) is null)
            return new ResultActionResult<IReadOnlyList<SlotProfileDto>>(
                ServiceResult<IReadOnlyList<SlotProfileDto>>.Fail("NOT_FOUND", "NOT_FOUND", 404));

        // The club comes from the route here, and only here: the endpoint is a player surface, so
        // it names the club it is asking about and the context follows that choice.
        clubContext.SetClub(clubId);
        clubContext.SetCrossTenant(false);
        // The caller is the viewer here too: this is the route the player app reads its board from, so a
        // picture they reported has to be left out of this payload exactly as it is on /slots.
        return new ResultActionResult<IReadOnlyList<SlotProfileDto>>(await slotService.GetSlotsAsync(date, User.GetUserId()));
    }

    [HttpGet("{clubId:guid}/slots/days")]
    public async Task<IActionResult> Days(Guid clubId, [FromQuery] DateOnly from, [FromQuery] DateOnly to)
    {
        if (await ActiveClubAsync(clubId) is null)
            return new ResultActionResult<IReadOnlyList<SlotDayDto>>(
                ServiceResult<IReadOnlyList<SlotDayDto>>.Fail("NOT_FOUND", "NOT_FOUND", 404));

        clubContext.SetClub(clubId);
        clubContext.SetCrossTenant(false);
        return new ResultActionResult<IReadOnlyList<SlotDayDto>>(await slotService.GetDaysAsync(from, to));
    }

    private async Task<Club?> ActiveClubAsync(Guid clubId)
    {
        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(clubId);
        return club is { Status: ClubStatus.ACTIVE } ? club : null;
    }
}
