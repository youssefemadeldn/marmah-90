using Marmah90.Services.Services.AnnouncementService;
using Marmah90.Services.Services.AnnouncementService.Dtos;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.Services.Services.DeviceService;
using Marmah90.Services.Services.DeviceService.Dtos;
using Marmah90.Services.Services.SettingsService;
using Marmah90.Services.Services.SettingsService.Dtos;
using Marmah90.Services.Services.MediaService;
using Marmah90.Services.Services.SlotService;
using Marmah90.Services.Services.SlotService.Dtos;
using Marmah90.Services.Services.UserService;
using Marmah90.Services.Services.UserService.Dtos;
using Marmah90.WebAPI.Helpers;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Marmah90.WebAPI.Controllers;

[Authorize]
public class PitchController(ISettingsService settingsService) : ApiControllerBase
{
    [HttpGet("pitch")]
    public async Task<IActionResult> Get()
        => new ResultActionResult<PitchInfoDto>(await settingsService.GetPitchInfoAsync());
}

[Authorize]
[Route("api/v{version:apiVersion}/me")]
public class MeController(IUserService userService, IDeviceService deviceService) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> Get()
        => new ResultActionResult<UserDetailsDto>(await userService.GetMeAsync(User.GetUserId()));

    [HttpPut]
    public async Task<IActionResult> Update(UpdateProfileDto dto)
        => new ResultActionResult<UserDetailsDto>(await userService.UpdateMeAsync(User.GetUserId(), dto));

    // The caller deletes their own account. There is no id in the route and none in the
    // body: the account is the one the access token belongs to, so this cannot be pointed
    // at somebody else's account.
    [HttpDelete]
    public async Task<IActionResult> Delete()
        => new ResultActionResult(await userService.DeleteMeAsync(User.GetUserId()));

    [HttpPost("devices")]
    public async Task<IActionResult> RegisterDevice(RegisterDeviceDto dto)
        => new ResultActionResult(await deviceService.RegisterAsync(User.GetUserId(), dto));

    [HttpDelete("devices/{fcmToken}")]
    public async Task<IActionResult> UnregisterDevice(string fcmToken)
        => new ResultActionResult(await deviceService.UnregisterAsync(User.GetUserId(), fcmToken));
}

[Authorize]
[Route("api/v{version:apiVersion}/me/notifications")]
public class NotificationsController(INotificationService notificationService) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List([FromQuery] int? page, [FromQuery] int? pageSize)
        => PagedResult.From(await notificationService.ListAsync(User.GetUserId(), Paging(page, pageSize)));

    [HttpGet("unread-count")]
    public async Task<IActionResult> Unread()
        => new ResultActionResult<UnreadCountDto>(await notificationService.UnreadCountAsync(User.GetUserId()));

    [HttpPost("{id:guid}/read")]
    public async Task<IActionResult> MarkRead(Guid id)
        => new ResultActionResult(await notificationService.MarkReadAsync(User.GetUserId(), id));

    [HttpPost("read-all")]
    public async Task<IActionResult> MarkAllRead()
        => new ResultActionResult(await notificationService.MarkAllReadAsync(User.GetUserId()));

    [HttpPost("test")]
    public async Task<IActionResult> SendTest()
        => new ResultActionResult<PushTestResultDto>(await notificationService.SendTestAsync(User.GetUserId()));

    [HttpGet("settings")]
    public async Task<IActionResult> GetSettings()
        => new ResultActionResult<NotificationSettingsDto>(await notificationService.GetSettingsAsync(User.GetUserId()));

    [HttpPut("settings")]
    public async Task<IActionResult> UpdateSettings(NotificationSettingsDto dto)
        => new ResultActionResult<NotificationSettingsDto>(await notificationService.UpdateSettingsAsync(User.GetUserId(), dto));
}

[Authorize]
[Route("api/v{version:apiVersion}/slots")]
public class SlotsController(ISlotService slotService) : ApiControllerBase
{
    [HttpGet]
    public async Task<IActionResult> GetByDate([FromQuery] DateOnly date)
        // The caller is the viewer: a picture they reported is left out of their payload, and only theirs.
        => new ResultActionResult<IReadOnlyList<SlotProfileDto>>(await slotService.GetSlotsAsync(date, User.GetUserId()));

    [HttpGet("days")]
    public async Task<IActionResult> GetDays([FromQuery] DateOnly from, [FromQuery] DateOnly to)
        => new ResultActionResult<IReadOnlyList<SlotDayDto>>(await slotService.GetDaysAsync(from, to));
}

[Authorize]
[Route("api/v{version:apiVersion}/media/reports")]
public class MediaReportsController(IMediaReportService reports) : ApiControllerBase
{
    /// <summary>Report a person's picture. The reporter is the caller; the body cannot name anyone else.</summary>
    [HttpPost]
    public async Task<IActionResult> Report(ReportMediaDto dto)
        => new ResultActionResult<MediaReportDto>(await reports.ReportAsync(User.GetUserId(), dto));
}

[Authorize]
[Route("api/v{version:apiVersion}/bookings")]
public class BookingsController(IBookingService bookingService) : ApiControllerBase
{
    [HttpPost]
    public async Task<IActionResult> Hold(HoldBookingDto dto)
        => new ResultActionResult<BookingDetailsDto>(await bookingService.HoldAsync(User.GetUserId(), dto));

    [HttpPost("{id:guid}/confirm")]
    public async Task<IActionResult> Confirm(Guid id)
        => new ResultActionResult<BookingDetailsDto>(await bookingService.ConfirmAsync(User.GetUserId(), id));

    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Cancel(Guid id)
        => new ResultActionResult<BookingDetailsDto>(await bookingService.CancelAsync(User.GetUserId(), id));

    [HttpGet("mine")]
    public async Task<IActionResult> Mine([FromQuery] string scope = "upcoming", int? page = null, int? pageSize = null)
        => PagedResult.From(await bookingService.GetMineAsync(
            User.GetUserId(), !scope.Equals("past", StringComparison.OrdinalIgnoreCase), Paging(page, pageSize)));

    [HttpGet("{id:guid}")]
    public async Task<IActionResult> Get(Guid id)
        => new ResultActionResult<BookingDetailsDto>(await bookingService.GetAsync(User.GetUserId(), id));
}
