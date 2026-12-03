using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Specifications.BookingSpecifications;
using Marmah90.Repository.Specifications.TokenSpecifications;
using Marmah90.Services.Abstractions;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.BookingService;

public interface IBookingMaintenanceService
{
    Task<int> ExpireHoldsAsync();
    Task<int> SendRemindersAsync();
}

public class BookingMaintenanceService(
    IUnitOfWork unitOfWork,
    IClock clock,
    IPushSender pushSender,
    Marmah90.Services.Services.SlotService.ISlotEvents slotEvents,
    ILogger<BookingMaintenanceService> logger) : IBookingMaintenanceService
{
    public async Task<int> ExpireHoldsAsync()
    {
        var now = clock.UtcNow;
        var expired = await unitOfWork.Repository<Booking, Guid>()
            .ListAllWithSpecAsync(BookingWithSpecs.ExpiredHolds(now));

        foreach (var booking in expired)
        {
            booking.Status = BookingStatus.Expired;
            booking.CancelledBy = CancelledBy.System;
            booking.CancelledAt = now;
        }

        if (expired.Count > 0)
        {
            await unitOfWork.SaveChangesAsync();
            logger.LogInformation("Expired {Count} stale holds", expired.Count);
            foreach (var date in expired.Select(b => b.Slot.BusinessDate).Distinct())
                await slotEvents.ChangedAsync(date);
        }

        return expired.Count;
    }

    public async Task<int> SendRemindersAsync()
    {
        var now = clock.UtcNow;
        var settings = await unitOfWork.GetPitchSettingsAsync();
        var horizon = now.AddMinutes(settings.ReminderMinutesBefore);

        var due = await unitOfWork.Repository<Booking, Guid>()
            .ListAllWithSpecAsync(BookingWithSpecs.DueForReminder(now, horizon));
        if (due.Count == 0) return 0;

        // One query for every user's devices, never one per booking.
        var userIds = due.Select(b => b.UserId!.Value).Distinct().ToList();
        var devices = await unitOfWork.Repository<DeviceToken, Guid>()
            .ListAllWithSpecAsync(new DeviceTokenWithSpecs(userIds));
        var devicesByUser = devices.ToLookup(d => d.UserId);

        var sent = 0;
        var invalidAll = new List<string>();
        foreach (var booking in due)
        {
            var userDevices = devicesByUser[booking.UserId!.Value].ToList();
            if (userDevices.Count == 0) continue;

            try
            {
                var arabic = booking.User?.PreferredLanguage == AppLanguage.Ar;
                var local = Helper.PitchClock.ToLocal(booking.Slot.StartsAt, Helper.PitchClock.Zone(settings));
                var time = local.ToString("h:mm tt", System.Globalization.CultureInfo.InvariantCulture);
                var pushResult = await pushSender.SendAsync(
                    userDevices.Select(d => d.FcmToken).ToList(),
                    arabic ? "تذكير بالحجز" : "Booking reminder",
                    arabic ? $"حجزك يبدأ الساعة {time}." : $"Your booking starts at {time}.",
                    new Dictionary<string, string> { ["bookingId"] = booking.Id.ToString(), ["type"] = "reminder" });

                invalidAll.AddRange(pushResult.Invalid);
                booking.ReminderSentAt = now;
                sent++;
            }
            catch (Exception ex)
            {
                logger.LogWarning(ex, "Reminder push failed for booking {BookingId}", booking.Id);
            }
        }

        var repo = unitOfWork.Repository<DeviceToken, Guid>();
        foreach (var device in devices.Where(d => invalidAll.Contains(d.FcmToken)))
            repo.Delete(device);

        await unitOfWork.SaveChangesAsync();
        logger.LogInformation("Sent {Count} reminders", sent);
        return sent;
    }
}
