using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.AnnouncementService;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.MediaService;
using Marmah90.Services.Services.SlotService;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.BackgroundJobs;

public class HoldExpirationService(IServiceScopeFactory scopeFactory, ILogger<HoldExpirationService> logger)
    : BackgroundService
{
    private static readonly TimeSpan Interval = TimeSpan.FromSeconds(30);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(Interval);
        while (!stoppingToken.IsCancellationRequested && await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await using var scope = scopeFactory.CreateAsyncScope();
                // This job processes every club's rows, so it reads cross-tenant: a club-scoped
                // context would hide every hold but one club's.
                scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
                await scope.ServiceProvider.GetRequiredService<IBookingMaintenanceService>().ExpireHoldsAsync();
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "{Job} cycle failed", nameof(HoldExpirationService));
            }
        }
    }
}

public class ReminderService(IServiceScopeFactory scopeFactory, ILogger<ReminderService> logger) : BackgroundService
{
    private static readonly TimeSpan Interval = TimeSpan.FromMinutes(1);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(Interval);
        while (!stoppingToken.IsCancellationRequested && await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await using var scope = scopeFactory.CreateAsyncScope();
                scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
                await scope.ServiceProvider.GetRequiredService<IBookingMaintenanceService>().SendRemindersAsync();
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "{Job} cycle failed", nameof(ReminderService));
            }
        }
    }
}

public class AnnouncementDispatchService(IServiceScopeFactory scopeFactory, ILogger<AnnouncementDispatchService> logger)
    : BackgroundService
{
    private static readonly TimeSpan Interval = TimeSpan.FromSeconds(15);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(Interval);
        while (!stoppingToken.IsCancellationRequested && await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await using var scope = scopeFactory.CreateAsyncScope();
                scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
                await scope.ServiceProvider.GetRequiredService<IAnnouncementService>().DispatchDueAsync(stoppingToken);
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "{Job} cycle failed", nameof(AnnouncementDispatchService));
            }
        }
    }
}

// Tops up slots ahead of the booking window. Runs once at start and then every 6 hours.
public class SlotGenerationService(IServiceScopeFactory scopeFactory, ILogger<SlotGenerationService> logger)
    : BackgroundService
{
    private static readonly TimeSpan Interval = TimeSpan.FromHours(6);
    private const int MarginDays = 7;

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(Interval);
        do
        {
            try
            {
                await using var scope = scopeFactory.CreateAsyncScope();
                var unitOfWork = scope.ServiceProvider.GetRequiredService<IUnitOfWork>();
                var clock = scope.ServiceProvider.GetRequiredService<IClock>();
                var clubContext = scope.ServiceProvider.GetRequiredService<IClubContext>();
                var slotService = scope.ServiceProvider.GetRequiredService<ISlotService>();

                // One club at a time, from every active club: each club's own settings decide its
                // window, and one club's broken settings row must not stop the others.
                clubContext.SetCrossTenant(true);
                var clubs = await unitOfWork.Repository<Club, Guid>().ListAllAsync();
                foreach (var club in clubs.Where(c => c.Status == ClubStatus.ACTIVE))
                {
                    try
                    {
                        clubContext.SetClub(club.Id);
                        var pitch = await unitOfWork.GetPitchAsync(club.Id);
                        if (pitch is null)
                        {
                            logger.LogWarning("Club {ClubId} has no active pitch, nothing to generate", club.Id);
                            continue;
                        }

                        var settings = await unitOfWork.GetPitchSettingsAsync(club.Id);
                        var today = PitchClock.TodayBusinessDate(clock.UtcNow, settings);
                        var to = today.AddDays((settings.BookingWindowDays ?? 60) + MarginDays);
                        var result = await slotService.EnsureGeneratedAsync(pitch.Id, today, to);
                        logger.LogInformation("Slot top-up for club {ClubId} created {Created} skipped {Skipped}",
                            club.Id, result.Created, result.Skipped);
                    }
                    catch (Exception ex)
                    {
                        logger.LogError(ex, "{Job} cycle failed for club {ClubId}", nameof(SlotGenerationService), club.Id);
                    }
                }
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "{Job} cycle failed", nameof(SlotGenerationService));
            }
        }
        while (!stoppingToken.IsCancellationRequested && await timer.WaitForNextTickAsync(stoppingToken));
    }
}

// The other end of a takedown. A picture the portal removed keeps its object for the grace period so the
// removal can be undone; once the window has passed this job deletes the object and the row. Runs every
// six hours and at start, so a deploy does not leave a due picture waiting for the next tick.
public class MediaGracePeriodService(IServiceScopeFactory scopeFactory, ILogger<MediaGracePeriodService> logger)
    : BackgroundService
{
    private static readonly TimeSpan Interval = TimeSpan.FromHours(6);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(Interval);
        do
        {
            try
            {
                await using var scope = scopeFactory.CreateAsyncScope();
                // Every club's pictures, so cross-tenant: a club-scoped context would see one club's rows.
                scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
                await scope.ServiceProvider.GetRequiredService<IMediaService>().PurgeRemovedAsync(stoppingToken);
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "{Job} cycle failed", nameof(MediaGracePeriodService));
            }
        }
        while (!stoppingToken.IsCancellationRequested && await timer.WaitForNextTickAsync(stoppingToken));
    }
}
