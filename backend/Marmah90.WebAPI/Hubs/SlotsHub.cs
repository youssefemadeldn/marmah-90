using System.Collections.Concurrent;
using Marmah90.Services.Abstractions;
using Marmah90.WebAPI.Helpers;
using Marmah90.Services.Services.SlotService;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;

namespace Marmah90.WebAPI.Hubs;

/// <summary>
/// Live "this day changed" feed. Clients join the days visible on their screen and
/// receive a small poke (slotsChanged { date }); they then re-pull the day over REST,
/// which stays the single source of truth. Group names mirror the FCM topics from
/// <see cref="SlotEvents"/> so both channels share one fan-out scheme.
/// </summary>
[Authorize]
public class SlotsHub : Hub
{
    /// <summary>Days a screen can legitimately show is a handful; this caps a broken client.</summary>
    public const int MaxDayGroupsPerConnection = 10;

    private static readonly ConcurrentDictionary<string, HashSet<string>> GroupsByConnection = new();

    public async Task JoinDay(string clubId, string date)
    {
        var club = ParseClub(clubId);
        // A player may watch any club they can book at; a club admin only its own.
        if (Context.User?.GetRole() == Data.Enums.UserRole.CLUB_ADMIN && Context.User.GetClubId() != club)
            throw new HubException("You can only watch your own club's days.");
        var group = SlotEvents.TopicFor(club, ParseDay(date));
        var groups = GroupsByConnection.GetOrAdd(Context.ConnectionId, _ => new HashSet<string>());
        lock (groups)
        {
            if (groups.Contains(group)) return;
            if (groups.Count >= MaxDayGroupsPerConnection)
                throw new HubException($"Too many day groups (max {MaxDayGroupsPerConnection}).");
            groups.Add(group);
        }
        await Groups.AddToGroupAsync(Context.ConnectionId, group);
    }

    public async Task LeaveDay(string clubId, string date)
    {
        var group = SlotEvents.TopicFor(ParseClub(clubId), ParseDay(date));
        if (GroupsByConnection.TryGetValue(Context.ConnectionId, out var groups))
            lock (groups) groups.Remove(group);
        await Groups.RemoveFromGroupAsync(Context.ConnectionId, group);
    }

    public override Task OnDisconnectedAsync(Exception? exception)
    {
        GroupsByConnection.TryRemove(Context.ConnectionId, out _);
        return base.OnDisconnectedAsync(exception);
    }

    private static Guid ParseClub(string clubId)
        => Guid.TryParse(clubId, out var club)
            ? club
            : throw new HubException("clubId must be a club id");

    private static DateOnly ParseDay(string date)
        => DateOnly.TryParseExact(date, "yyyy-MM-dd", out var day)
            ? day
            : throw new HubException("date must be yyyy-MM-dd");
}

/// <summary>Live broadcaster backed by the SignalR hub; registered in the WebAPI host only.</summary>
public class SignalRSlotLiveBroadcaster(IHubContext<SlotsHub> hubContext) : ISlotLiveBroadcaster
{
    public const string EventName = "slotsChanged";

    public Task BroadcastAsync(Guid clubId, DateOnly businessDate, CancellationToken ct = default)
        => hubContext.Clients.Group(SlotEvents.TopicFor(clubId, businessDate))
            .SendCoreAsync(EventName, new object?[]
            {
                new { clubId = clubId.ToString(), date = businessDate.ToString("yyyy-MM-dd") },
            }, ct);
}
