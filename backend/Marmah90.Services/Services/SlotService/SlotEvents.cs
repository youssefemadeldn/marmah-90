using Marmah90.Services.Abstractions;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.SlotService;

/// <summary>
/// Silent "something changed on this day" signal. Apps subscribed to the day refetch
/// their visible slots. Delivered two ways: a live broadcast to connected apps (fast,
/// primary) and a data-only FCM topic message (background/closed apps, backup).
/// Neither carries state: apps re-pull the day over REST, the single source of truth.
/// </summary>
public interface ISlotEvents
{
    Task ChangedAsync(Guid clubId, DateOnly businessDate, CancellationToken ct = default);
}

public class SlotEvents(IPushSender pushSender, ISlotLiveBroadcaster liveBroadcaster, ILogger<SlotEvents> logger) : ISlotEvents
{
    // One topic per club and day: a club's slot change must not wake every other club's apps.
    public static string TopicFor(Guid clubId, DateOnly businessDate) => $"slots-{clubId}-{businessDate:yyyy-MM-dd}";

    public async Task ChangedAsync(Guid clubId, DateOnly businessDate, CancellationToken ct = default)
    {
        try
        {
            await liveBroadcaster.BroadcastAsync(clubId, businessDate, ct);
        }
        catch (Exception ex)
        {
            // A live-broadcast failure never blocks the mutation that already happened,
            // and never stops the FCM fallback below.
            logger.LogWarning(ex, "slots_changed live broadcast failed for club {ClubId} on {Date}", clubId, businessDate);
        }

        try
        {
            await pushSender.SendToTopicAsync(TopicFor(clubId, businessDate), new Dictionary<string, string>
            {
                ["type"] = "slots_changed",
                ["clubId"] = clubId.ToString(),
                ["date"] = businessDate.ToString("yyyy-MM-dd"),
            }, ct);
        }
        catch (Exception ex)
        {
            // A push failure never blocks the mutation that already happened.
            logger.LogWarning(ex, "slots_changed push failed for club {ClubId} on {Date}", clubId, businessDate);
        }
    }
}
