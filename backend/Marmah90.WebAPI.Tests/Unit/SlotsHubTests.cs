using FluentAssertions;
using Marmah90.WebAPI.Helpers;
using Marmah90.WebAPI.Hubs;
using Microsoft.AspNetCore.SignalR;
using Moq;

namespace Marmah90.WebAPI.Tests.Unit;

// The hub is the live fan-out: day groups, a per-connection cap, and a payload-free poke.
public class SlotsHubTests
{
    private const string Club = "3f2b8c1e-0000-4000-8000-000000000001";

    private static SlotsHub NewHub(string connectionId, out Mock<IGroupManager> groups,
        System.Security.Claims.ClaimsPrincipal? user = null)
    {
        var hub = new SlotsHub();
        var context = new Mock<HubCallerContext>();
        context.SetupGet(c => c.ConnectionId).Returns(connectionId);
        context.SetupGet(c => c.User).Returns(user!);
        groups = new Mock<IGroupManager>();
        hub.Context = context.Object;
        hub.Groups = groups.Object;
        return hub;
    }

    [Fact]
    public async Task JoinDay_adds_the_connection_to_the_day_group()
    {
        var hub = NewHub(Guid.NewGuid().ToString(), out var groups);
        await hub.JoinDay(Club, "2026-12-03");
        groups.Verify(g => g.AddToGroupAsync(hub.Context.ConnectionId, $"slots-{Club}-2026-12-03", It.IsAny<CancellationToken>()), Times.Once);
    }

    [Fact]
    public async Task JoinDay_rejects_a_bad_date()
    {
        var hub = NewHub(Guid.NewGuid().ToString(), out _);
        var act = () => hub.JoinDay(Club, "tomorrow");
        await act.Should().ThrowAsync<HubException>();
    }

    [Fact]
    public async Task A_club_admin_cannot_watch_another_club()
    {
        var hub = NewHub(Guid.NewGuid().ToString(), out _, Principal("CLUB_ADMIN", Club));
        var act = () => hub.JoinDay("3f2b8c1e-0000-4000-8000-000000000002", "2026-12-03");
        await act.Should().ThrowAsync<HubException>();
    }

    [Fact]
    public async Task A_club_admin_watches_its_own_club()
    {
        var hub = NewHub(Guid.NewGuid().ToString(), out var groups, Principal("CLUB_ADMIN", Club));
        await hub.JoinDay(Club, "2026-12-03");
        groups.Verify(g => g.AddToGroupAsync(It.IsAny<string>(), $"slots-{Club}-2026-12-03",
            It.IsAny<CancellationToken>()), Times.Once);
    }

    [Fact]
    public async Task A_player_may_watch_any_club_it_can_book_at()
    {
        var hub = NewHub(Guid.NewGuid().ToString(), out var groups, Principal("PLAYER", null));
        await hub.JoinDay("3f2b8c1e-0000-4000-8000-000000000002", "2026-12-03");
        groups.Verify(g => g.AddToGroupAsync(It.IsAny<string>(),
            "slots-3f2b8c1e-0000-4000-8000-000000000002-2026-12-03", It.IsAny<CancellationToken>()), Times.Once);
    }

    private static System.Security.Claims.ClaimsPrincipal Principal(string role, string? clubId)
    {
        var claims = new List<System.Security.Claims.Claim>
        {
            new(System.Security.Claims.ClaimTypes.NameIdentifier, Guid.NewGuid().ToString()),
            new(System.Security.Claims.ClaimTypes.Role, role),
        };
        if (clubId is not null) claims.Add(new System.Security.Claims.Claim(ClaimsExtensions.ClubIdClaim, clubId));
        return new System.Security.Claims.ClaimsPrincipal(
            new System.Security.Claims.ClaimsIdentity(claims, "test"));
    }

    [Fact]
    public async Task JoinDay_rejects_a_bad_club_id()
    {
        var hub = NewHub(Guid.NewGuid().ToString(), out _);
        var act = () => hub.JoinDay("not-a-club", "2026-12-03");
        await act.Should().ThrowAsync<HubException>();
    }

    [Fact]
    public async Task Joining_the_same_day_twice_joins_once()
    {
        var hub = NewHub(Guid.NewGuid().ToString(), out var groups);
        await hub.JoinDay(Club, "2026-12-03");
        await hub.JoinDay(Club, "2026-12-03");
        groups.Verify(g => g.AddToGroupAsync(It.IsAny<string>(), $"slots-{Club}-2026-12-03", It.IsAny<CancellationToken>()), Times.Once);
    }

    [Fact]
    public async Task The_eleventh_day_group_is_refused()
    {
        var hub = NewHub(Guid.NewGuid().ToString(), out _);
        for (var i = 1; i <= SlotsHub.MaxDayGroupsPerConnection; i++)
            await hub.JoinDay(Club, $"2026-12-{i:00}");
        var act = () => hub.JoinDay(Club, "2027-01-15");
        await act.Should().ThrowAsync<HubException>();
    }

    [Fact]
    public async Task LeaveDay_removes_the_group_and_frees_a_slot()
    {
        var hub = NewHub(Guid.NewGuid().ToString(), out var groups);
        await hub.JoinDay(Club, "2026-12-03");
        await hub.LeaveDay(Club, "2026-12-03");
        groups.Verify(g => g.RemoveFromGroupAsync(hub.Context.ConnectionId, $"slots-{Club}-2026-12-03", It.IsAny<CancellationToken>()), Times.Once);
        for (var i = 1; i <= SlotsHub.MaxDayGroupsPerConnection; i++)
            await hub.JoinDay(Club, $"2026-12-{i:00}");
    }

    [Fact]
    public async Task Broadcaster_pokes_the_day_group_with_only_the_date()
    {
        var clients = new Mock<IHubClients>();
        var proxy = new Mock<IClientProxy>();
        var hubContext = new Mock<IHubContext<SlotsHub>>();
        hubContext.SetupGet(h => h.Clients).Returns(clients.Object);
        clients.Setup(c => c.Group($"slots-{Club}-2026-12-03")).Returns(proxy.Object);

        var broadcaster = new SignalRSlotLiveBroadcaster(hubContext.Object);
        await broadcaster.BroadcastAsync(Guid.Parse(Club), new DateOnly(2026, 12, 3));

        proxy.Verify(p => p.SendCoreAsync(
            SignalRSlotLiveBroadcaster.EventName,
            It.Is<object?[]>(args => args.Length == 1 && args[0]!.ToString()!.Contains("2026-12-03")),
            It.IsAny<CancellationToken>()), Times.Once);
    }

    [Fact]
    public void The_hub_requires_authorization()
        => typeof(SlotsHub).GetCustomAttributes(typeof(Microsoft.AspNetCore.Authorization.AuthorizeAttribute), inherit: true)
            .Should().NotBeEmpty();
}
