using Marmah90.Services.Services.AnnouncementService;
using Marmah90.Services.Services.AnnouncementService.Dtos;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.Services.Services.ClubService;
using Marmah90.Services.Services.ClubService.Dtos;
using Marmah90.Services.Services.SettingsService;
using Marmah90.Services.Services.SettingsService.Dtos;
using Marmah90.Services.Services.SlotService;
using Marmah90.Services.Services.VenueHistoryService;
using Marmah90.Services.Services.VenueHistoryService.Dtos;
using Marmah90.Services.Services.SlotService.Dtos;
using Marmah90.Services.Services.UserService;
using Marmah90.Services.Services.UserService.Dtos;
using Marmah90.WebAPI.Extensions;
using Marmah90.WebAPI.Helpers;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Marmah90.WebAPI.Controllers;

[Authorize(Policy = Policies.ClubAdmin)]
[Route("api/v{version:apiVersion}/admin")]
public class AdminSlotsController(ISlotService slotService) : ApiControllerBase
{
    [HttpGet("schedule")]
    public async Task<IActionResult> Schedule([FromQuery] DateOnly date)
        => new ResultActionResult<IReadOnlyList<AdminSlotDto>>(await slotService.GetScheduleAsync(date));

    [HttpGet("slots")]
    public async Task<IActionResult> Range([FromQuery] DateOnly from, [FromQuery] DateOnly to)
        => new ResultActionResult<IReadOnlyList<AdminSlotDto>>(await slotService.GetRangeAsync(from, to));

    [HttpPost("slots")]
    public async Task<IActionResult> Create(CreateSlotDto dto)
        => new ResultActionResult<AdminSlotDto>(await slotService.CreateAsync(dto));

    [HttpPut("slots/{id:guid}")]
    public async Task<IActionResult> Update(Guid id, UpdateSlotDto dto)
        => new ResultActionResult<AdminSlotDto>(await slotService.UpdateAsync(id, dto));

    [HttpDelete("slots/{id:guid}")]
    public async Task<IActionResult> Delete(Guid id)
        => new ResultActionResult(await slotService.DeleteAsync(id));

    [HttpPost("slots/generate")]
    public async Task<IActionResult> Generate(GenerateSlotsDto dto)
        => new ResultActionResult<GenerateSlotsResultDto>(await slotService.GenerateAsync(dto));

    [HttpPut("slots/prices")]
    public async Task<IActionResult> SetPrices(BulkPriceDto dto)
        => new ResultActionResult<BulkPriceResultDto>(await slotService.SetPricesAsync(dto));
}

/// <summary>
/// The venue's own numbers, read from the booking record that holds no personal
/// data, so they do not drop when a player deletes their account.
/// </summary>
[Authorize(Policy = Policies.ClubAdmin)]
[Route("api/v{version:apiVersion}/admin/venue-history")]
public class AdminVenueHistoryController(IVenueHistoryService venueHistoryService) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> Summary([FromQuery] DateOnly? from, [FromQuery] DateOnly? to)
    {
        var today = DateOnly.FromDateTime(DateTime.UtcNow);
        return new ResultActionResult<VenueHistorySummaryDto>(
            await venueHistoryService.GetSummaryAsync(from ?? today.AddDays(-30), to ?? today));
    }
}

[Authorize(Policy = Policies.ClubAdmin)]
[Route("api/v{version:apiVersion}/admin/bookings")]
public class AdminBookingsController(IBookingService bookingService) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List(
        [FromQuery] DateOnly? date, [FromQuery] string? status, [FromQuery] string? q,
        [FromQuery] int? page, [FromQuery] int? pageSize)
        => PagedResult.From(await bookingService.ListAsync(date, status, q, Paging(page, pageSize)));

    [HttpGet("{id:guid}")]
    public async Task<IActionResult> Get(Guid id)
        => new ResultActionResult<AdminBookingDetailsDto>(await bookingService.GetAdminAsync(id));

    [HttpPost]
    public async Task<IActionResult> Create(CreateAdminBookingDto dto)
        => new ResultActionResult<AdminBookingDetailsDto>(await bookingService.CreateAsync(dto));

    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Cancel(Guid id, [FromBody] CancelBookingDto? dto)
        => new ResultActionResult<AdminBookingDetailsDto>(
            await bookingService.AdminCancelAsync(User.GetUserId(), id, dto ?? new CancelBookingDto()));
}

[Authorize(Policy = Policies.ClubAdmin)]
[Route("api/v{version:apiVersion}/admin/club")]
public class AdminClubController(IClubService clubService) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> Get()
        => new ResultActionResult<ClubProfileDto>(await clubService.GetOwnAsync());

    // Status, commission and the logo are not on the DTO: a club admin edits its display fields
    // and nothing platform-owned.
    [HttpPut]
    public async Task<IActionResult> Update(UpdateClubDto dto)
        => new ResultActionResult<ClubProfileDto>(await clubService.UpdateOwnAsync(dto));
}

[Authorize(Policy = Policies.ClubAdmin)]
[Route("api/v{version:apiVersion}/admin/settings")]
public class AdminSettingsController(ISettingsService settingsService) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> Get()
        => new ResultActionResult<SettingsDetailsDto>(await settingsService.GetAsync());

    [HttpPut]
    public async Task<IActionResult> Update(UpdateSettingsDto dto)
        => new ResultActionResult<SettingsDetailsDto>(await settingsService.UpdateAsync(dto));
}

[Authorize(Policy = Policies.ClubAdmin)]
[Route("api/v{version:apiVersion}/admin/users")]
public class AdminUsersController(IUserService userService) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List([FromQuery] string? q, [FromQuery] int? page, [FromQuery] int? pageSize)
        => PagedResult.From(await userService.ListAsync(q, Paging(page, pageSize)));

    [HttpPut("{id:guid}/block")]
    public async Task<IActionResult> Block(Guid id, BlockUserDto dto)
        => new ResultActionResult<UserProfileDto>(await userService.BlockAsync(id, dto));
}

[Authorize(Policy = Policies.ClubAdmin)]
[Route("api/v{version:apiVersion}/admin/announcements")]
public class AdminAnnouncementsController(IAnnouncementService announcementService) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List([FromQuery] int? page, [FromQuery] int? pageSize)
        => PagedResult.From(await announcementService.ListAsync(Paging(page, pageSize)));

    [HttpPost("preview")]
    public async Task<IActionResult> Preview(AudiencePreviewRequestDto dto)
        => new ResultActionResult<AudiencePreviewDto>(await announcementService.PreviewAsync(dto));

    [HttpPost]
    public async Task<IActionResult> Create(CreateAnnouncementDto dto)
        => new ResultActionResult<AnnouncementDto>(await announcementService.CreateAsync(User.GetUserId(), dto));

    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Cancel(Guid id)
        => new ResultActionResult<AnnouncementDto>(await announcementService.CancelAsync(id));
}
