using Marmah90.Repository.Specifications.TokenSpecifications;
using Marmah90.Services.Services.BookingService;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Specifications.AnnouncementSpecifications;
using Marmah90.Repository.Specifications.Paginated;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Resources;
using Marmah90.Services.Services.AnnouncementService.Dtos;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace Marmah90.Services.Services.AnnouncementService;

// Limits count announcements, never recipients. One announcement to every player is always allowed.
public class AnnouncementService(
    IUnitOfWork unitOfWork,
    IClubContext clubContext,
    IClock clock,
    IPushSender pushSender,
    IOptions<AnnouncementOptions> options,
    ILogger<AnnouncementService> logger,
    IStringLocalizer<SharedResource> localizer) : IAnnouncementService
{
    private const int PushBatchSize = 500;
    private readonly AnnouncementOptions _options = options.Value;

    public async Task<ServiceResult<AudiencePreviewDto>> PreviewAsync(AudiencePreviewRequestDto dto)
    {
        var audience = Enum.Parse<AnnouncementAudience>(dto.Audience, ignoreCase: true);
        // The audience is the request club's players: the count the admin sees is the count that
        // will be sent.
        var users = await unitOfWork.Repository<AppUser, Guid>()
            .ListAllWithSpecAsync(AudienceWithSpecs.For(clubContext.ClubId, audience, clock.UtcNow, withDevices: true));
        return ServiceResult<AudiencePreviewDto>.Ok(new AudiencePreviewDto
        {
            Recipients = users.Count,
            Devices = users.Sum(u => u.DeviceTokens.Count),
        });
    }

    public async Task<ServiceResult<AnnouncementDto>> CreateAsync(Guid adminId, CreateAnnouncementDto dto)
    {
        var now = clock.UtcNow;
        var repo = unitOfWork.Repository<Announcement, Guid>();

        var lastDay = await repo.ListAllWithSpecAsync(AnnouncementWithSpecs.CreatedBy(adminId, now.AddDays(-1)));
        if (lastDay.Any(a => (now - a.CreatedAt).TotalSeconds < _options.CooldownSeconds))
            return ServiceResult<AnnouncementDto>.Fail(localizer[ErrorCodes.AnnouncementCooldown],
                ErrorCodes.AnnouncementCooldown, 429);
        if (lastDay.Count(a => now - a.CreatedAt < TimeSpan.FromHours(1)) >= _options.MaxPerHour
            || lastDay.Count >= _options.MaxPerDay)
            return ServiceResult<AnnouncementDto>.Fail(localizer[ErrorCodes.AnnouncementRateLimited],
                ErrorCodes.AnnouncementRateLimited, 429);

        var scheduledFor = dto.ScheduledFor is { } at ? DateTime.SpecifyKind(at, DateTimeKind.Utc) : now;
        if (scheduledFor < now) scheduledFor = now;
        if (scheduledFor > now.AddDays(_options.MaxScheduleDays))
            return ServiceResult<AnnouncementDto>.ValidationError(new Dictionary<string, string[]>
            {
                ["scheduledFor"] = [localizer["Validation.Range"].Value],
            });

        var announcement = new Announcement
        {
            Id = Guid.NewGuid(),
            ClubId = clubContext.ClubId,
            Title = dto.Title.Trim(),
            Body = dto.Body.Trim(),
            TitleAr = dto.TitleAr.Trim(),
            BodyAr = dto.BodyAr.Trim(),
            Type = Enum.Parse<AnnouncementType>(dto.Type, ignoreCase: true),
            Audience = Enum.Parse<AnnouncementAudience>(dto.Audience, ignoreCase: true),
            Status = AnnouncementStatus.Scheduled,
            ScheduledFor = scheduledFor,
            CreatedByUserId = adminId,
            CreatedAt = now,
        };
        await repo.AddAsync(announcement);
        await unitOfWork.SaveChangesAsync();
        logger.LogInformation("Announcement {Id} created by {AdminId}, scheduled for {At}", announcement.Id, adminId, scheduledFor);
        return ServiceResult<AnnouncementDto>.Created(AnnouncementMapper.ToDto(announcement));
    }

    public async Task<ServiceResult<PaginatedResultDto<AnnouncementDto>>> ListAsync(PaginationSpecification paging)
    {
        var repo = unitOfWork.Repository<Announcement, Guid>();
        var spec = new AnnouncementWithSpecs(paging);
        var items = await repo.ListAllWithSpecAsync(spec);
        var total = await repo.CountWithSpecAsync(spec);
        return ServiceResult<PaginatedResultDto<AnnouncementDto>>.Ok(new PaginatedResultDto<AnnouncementDto>
        {
            Items = items.Select(AnnouncementMapper.ToDto).ToList(),
            Page = paging.PageIndex,
            PageSize = paging.PageSize,
            Total = total,
        });
    }

    public async Task<ServiceResult<AnnouncementDto>> CancelAsync(Guid id)
    {
        var repo = unitOfWork.Repository<Announcement, Guid>();
        var a = await repo.GetByIdWithSpecAsync(new AnnouncementWithSpecs(id));
        if (a is null)
            return ServiceResult<AnnouncementDto>.NotFound(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound);
        if (a.Status != AnnouncementStatus.Scheduled)
            return ServiceResult<AnnouncementDto>.Conflict(localizer[ErrorCodes.AnnouncementNotCancellable],
                ErrorCodes.AnnouncementNotCancellable);

        a.Status = AnnouncementStatus.Cancelled;
        await unitOfWork.SaveChangesAsync();
        return ServiceResult<AnnouncementDto>.Ok(AnnouncementMapper.ToDto(a));
    }

    public async Task<int> DispatchDueAsync(CancellationToken ct = default)
    {
        var due = await unitOfWork.Repository<Announcement, Guid>()
            .ListAllWithSpecAsync(AnnouncementWithSpecs.Due(clock.UtcNow));
        var sent = 0;
        foreach (var announcement in due)
        {
            try
            {
                // Claim first. A crash after this leaves it in Sending, so it is never sent twice.
                announcement.Status = AnnouncementStatus.Sending;
                await unitOfWork.SaveChangesAsync();
                await SendAsync(announcement, ct);
                sent++;
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "Announcement {Id} failed", announcement.Id);
                announcement.Status = AnnouncementStatus.Failed;
                announcement.SentAt = clock.UtcNow;
                await unitOfWork.SaveChangesAsync();
            }
        }

        return sent;
    }

    private async Task SendAsync(Announcement a, CancellationToken ct)
    {
        // The announcement's own club drives the audience: the dispatch job runs cross-tenant and
        // sends for every club, so the club cannot come from the context here.
        var users = await unitOfWork.Repository<AppUser, Guid>()
            .ListAllWithSpecAsync(AudienceWithSpecs.For(TenantClub.Of(a), a.Audience, clock.UtcNow, withDevices: true));

        var inbox = unitOfWork.Repository<UserNotification, Guid>();
        await inbox.AddRangeAsync(users.Select(u =>
        {
            var (title, body) = AnnouncementMapper.Resolve(a, u.PreferredLanguage == AppLanguage.Ar);
            return new UserNotification
            {
                Id = Guid.NewGuid(), UserId = u.Id, AnnouncementId = a.Id, Type = a.Type,
                Title = title, Body = body, CreatedAt = clock.UtcNow,
            };
        }).ToList());

        // Push only to players who allow this type, in each player's language.
        var allowed = users.Where(u => a.Type switch
        {
            AnnouncementType.Offer => u.NotifyOffers,
            AnnouncementType.ScheduleChange => u.NotifyScheduleChanges,
            _ => u.NotifyAnnouncements,
        }).ToList();
        var groups = allowed
            .GroupBy(u => AnnouncementMapper.Resolve(a, u.PreferredLanguage == AppLanguage.Ar))
            .Select(g => (Text: g.Key, Tokens: g.SelectMany(u => u.DeviceTokens.Select(d => d.FcmToken)).Distinct().ToList()))
            .ToList();
        var tokens = groups.SelectMany(g => g.Tokens).Distinct().ToList();

        var invalid = new HashSet<string>();
        var failedDevices = 0;
        foreach (var group in groups)
        foreach (var batch in group.Tokens.Chunk(PushBatchSize))
        {
            try
            {
                var result = await pushSender.SendAsync(batch, group.Text.Title, group.Text.Body,
                    new Dictionary<string, string> { ["type"] = "announcement", ["announcementId"] = a.Id.ToString() }, ct);
                foreach (var t in result.Invalid) invalid.Add(t);
                failedDevices += result.Failed;
            }
            catch (Exception ex)
            {
                failedDevices += batch.Length;
                logger.LogWarning(ex, "Push batch failed for announcement {Id}", a.Id);
            }
        }

        // Delivered means FCM accepted the device. Invalid tokens are deleted.
        if (invalid.Count > 0)
        {
            var deviceRepo = unitOfWork.Repository<DeviceToken, Guid>();
            foreach (var d in users.SelectMany(u => u.DeviceTokens).Where(d => invalid.Contains(d.FcmToken)))
                deviceRepo.Delete(d);
        }

        a.RecipientCount = users.Count;
        a.FailedCount = failedDevices;
        a.DeliveredCount = tokens.Count - a.FailedCount;
        a.Status = AnnouncementStatus.Sent;
        a.SentAt = clock.UtcNow;
        await unitOfWork.SaveChangesAsync();
        logger.LogInformation("Announcement {Id} sent to {Users} players, {Ok} devices ok, {Failed} failed",
            a.Id, users.Count, a.DeliveredCount, a.FailedCount);
    }
}

public class NotificationService(IUnitOfWork unitOfWork, IClock clock, IStringLocalizer<SharedResource> localizer, IPushSender pushSender)
    : INotificationService
{
    public async Task<ServiceResult<PushTestResultDto>> SendTestAsync(Guid userId)
    {
        var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdAsync(userId);
        var arabic = user?.PreferredLanguage == AppLanguage.Ar;
        var devices = await unitOfWork.Repository<DeviceToken, Guid>().ListAllWithSpecAsync(new DeviceTokenWithSpecs(userId));
        if (devices.Count == 0)
            return ServiceResult<PushTestResultDto>.Ok(new PushTestResultDto { Devices = 0, Delivered = 0, Failed = 0 });

        var result = await pushSender.SendAsync(devices.Select(d => d.FcmToken).ToList(),
            arabic ? "إشعار تجريبي" : "Test notification",
            arabic ? "لو وصلك هذا الإشعار فالإشعارات تعمل." : "If you can read this, notifications work.",
            new Dictionary<string, string> { ["type"] = "test" });
        await PushCleanup.DeleteInvalidAsync(unitOfWork, devices, result.Invalid);
        return ServiceResult<PushTestResultDto>.Ok(new PushTestResultDto
        {
            Devices = devices.Count, Delivered = devices.Count - result.Failed, Failed = result.Failed,
        });
    }

    public async Task<ServiceResult<PaginatedResultDto<NotificationDto>>> ListAsync(Guid userId, PaginationSpecification paging)
    {
        var repo = unitOfWork.Repository<UserNotification, Guid>();
        var spec = new UserNotificationWithSpecs(userId, paging);
        var items = await repo.ListAllWithSpecAsync(spec);
        var total = await repo.CountWithSpecAsync(spec);
        return ServiceResult<PaginatedResultDto<NotificationDto>>.Ok(new PaginatedResultDto<NotificationDto>
        {
            Items = items.Select(AnnouncementMapper.ToDto).ToList(),
            Page = paging.PageIndex,
            PageSize = paging.PageSize,
            Total = total,
        });
    }

    public async Task<ServiceResult<UnreadCountDto>> UnreadCountAsync(Guid userId)
    {
        var count = await unitOfWork.Repository<UserNotification, Guid>()
            .CountWithSpecAsync(UserNotificationWithSpecs.UnreadOf(userId));
        return ServiceResult<UnreadCountDto>.Ok(new UnreadCountDto { Unread = count });
    }

    public async Task<ServiceResult> MarkReadAsync(Guid userId, Guid id)
    {
        var n = await unitOfWork.Repository<UserNotification, Guid>()
            .GetByIdWithSpecAsync(new UserNotificationWithSpecs(userId, id));
        if (n is null) return ServiceResult.NotFound(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound);
        n.ReadAt ??= clock.UtcNow;
        await unitOfWork.SaveChangesAsync();
        return ServiceResult.Ok();
    }

    public async Task<ServiceResult> MarkAllReadAsync(Guid userId)
    {
        var unread = await unitOfWork.Repository<UserNotification, Guid>()
            .ListAllWithSpecAsync(UserNotificationWithSpecs.UnreadOf(userId));
        foreach (var n in unread) n.ReadAt = clock.UtcNow;
        if (unread.Count > 0) await unitOfWork.SaveChangesAsync();
        return ServiceResult.Ok();
    }

    public async Task<ServiceResult<NotificationSettingsDto>> GetSettingsAsync(Guid userId)
    {
        var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdAsync(userId);
        return user is null
            ? ServiceResult<NotificationSettingsDto>.NotFound(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound)
            : ServiceResult<NotificationSettingsDto>.Ok(ToDto(user));
    }

    public async Task<ServiceResult<NotificationSettingsDto>> UpdateSettingsAsync(Guid userId, NotificationSettingsDto dto)
    {
        var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdAsync(userId);
        if (user is null)
            return ServiceResult<NotificationSettingsDto>.NotFound(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound);
        user.NotifyAnnouncements = dto.Announcements;
        user.NotifyOffers = dto.Offers;
        user.NotifyScheduleChanges = dto.ScheduleChanges;
        await unitOfWork.SaveChangesAsync();
        return ServiceResult<NotificationSettingsDto>.Ok(ToDto(user));
    }

    private static NotificationSettingsDto ToDto(AppUser u) => new()
    {
        Announcements = u.NotifyAnnouncements, Offers = u.NotifyOffers, ScheduleChanges = u.NotifyScheduleChanges,
    };
}
