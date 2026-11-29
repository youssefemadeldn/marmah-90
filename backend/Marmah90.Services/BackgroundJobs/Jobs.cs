using Marmah90.Repository.Interfaces;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.AnnouncementService;
using Marmah90.Services.Services.BookingService;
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
                var settings = await unitOfWork.GetPitchSettingsAsync();

                var today = PitchClock.TodayBusinessDate(clock.UtcNow, settings);
                var to = today.AddDays((settings.BookingWindowDays ?? 60) + MarginDays);
                var result = await scope.ServiceProvider.GetRequiredService<ISlotService>().EnsureGeneratedAsync(today, to);
                logger.LogInformation("Slot top-up created {Created} skipped {Skipped}", result.Created, result.Skipped);
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "{Job} cycle failed", nameof(SlotGenerationService));
            }
        }
        while (!stoppingToken.IsCancellationRequested && await timer.WaitForNextTickAsync(stoppingToken));
    }
}
