using Marmah90.Services.Abstractions;

namespace Marmah90.Services.Infrastructure;

/// <summary>Default live broadcaster for hosts without SignalR (tests, tooling): does nothing.</summary>
public class NoOpSlotLiveBroadcaster : ISlotLiveBroadcaster
{
    public Task BroadcastAsync(Guid clubId, DateOnly businessDate, CancellationToken ct = default) => Task.CompletedTask;
}
