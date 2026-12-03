using Marmah90.Services.Abstractions;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.SlotService;

/// <summary>
/// Silent "something changed on this day" signal. Apps subscribed to the day's topic
/// refetch their visible slots. Data-only: nothing pops on screen.
/// </summary>
public interface ISlotEvents
{
    Task ChangedAsync(DateOnly businessDate, CancellationToken ct = default);
}

public class SlotEvents(IPushSender pushSender, ILogger<SlotEvents> logger) : ISlotEvents
{
    public static string TopicFor(DateOnly businessDate) => $"slots-{businessDate:yyyy-MM-dd}";

    public async Task ChangedAsync(DateOnly businessDate, CancellationToken ct = default)
    {
        try
        {
            await pushSender.SendToTopicAsync(TopicFor(businessDate), new Dictionary<string, string>
            {
                ["type"] = "slots_changed",
                ["date"] = businessDate.ToString("yyyy-MM-dd"),
            }, ct);
        }
        catch (Exception ex)
        {
            // A push failure never blocks the mutation that already happened.
            logger.LogWarning(ex, "slots_changed push failed for {Date}", businessDate);
        }
    }
}
