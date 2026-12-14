using FluentAssertions;
using Marmah90.Data.Entities;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.Services.Services.SlotService;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// Slot mutations publish a silent slots_changed message to the day's FCM topic so open apps refetch.
public class SlotEventsTests : IAsyncLifetime
{
    private readonly TestHost _host = new();
    private AppUser _player = null!;
    private List<Slot> _slots = null!;

    public async Task InitializeAsync()
    {
        _player = await _host.AddUserAsync("Player One");
        _slots = await _host.GenerateTodayAsync(days: 2);
    }

    public async Task DisposeAsync() => await _host.DisposeAsync();

    [Fact]
    public async Task Hold_confirm_and_cancel_each_notify_the_day_topic()
    {
        var slot = _slots[3];
        var topic = SlotEvents.TopicFor(slot.ClubId, slot.BusinessDate);

        var held = await _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(_player.Id, new HoldBookingDto { SlotId = slot.Id }));
        held.Success.Should().BeTrue();
        _host.Push.TopicMessages.Should().ContainSingle(m => m.Topic == topic && m.Data["type"] == "slots_changed");

        await _host.Run(sp => sp.GetRequiredService<IBookingService>().ConfirmAsync(_player.Id, held.Data!.Id));
        _host.Push.TopicMessages.Count(m => m.Topic == topic).Should().Be(2);

        await _host.Run(sp => sp.GetRequiredService<IBookingService>().CancelAsync(_player.Id, held.Data!.Id));
        _host.Push.TopicMessages.Count(m => m.Topic == topic).Should().Be(3);
        _host.Push.TopicMessages.Should().OnlyContain(m => m.Data["date"] == slot.BusinessDate.ToString("yyyy-MM-dd"));
    }

    [Fact]
    public async Task Slot_changes_also_broadcast_live_to_connected_apps()
    {
        var slot = _slots[3];
        var before = _host.Live.Broadcasts.Count(b => b.Date == slot.BusinessDate && b.ClubId == slot.ClubId);

        var held = await _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(_player.Id, new HoldBookingDto { SlotId = slot.Id }));
        held.Success.Should().BeTrue();
        await _host.Run(sp => sp.GetRequiredService<IBookingService>().ConfirmAsync(_player.Id, held.Data!.Id));
        await _host.Run(sp => sp.GetRequiredService<IBookingService>().CancelAsync(_player.Id, held.Data!.Id));

        _host.Live.Broadcasts.Count(b => b.Date == slot.BusinessDate && b.ClubId == slot.ClubId).Should().Be(before + 3);
    }

    [Fact]
    public async Task Expiring_a_hold_broadcasts_live_too()
    {
        var slot = _slots[3];
        var held = await _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(_player.Id, new HoldBookingDto { SlotId = slot.Id }));
        held.Success.Should().BeTrue();
        var before = _host.Live.Broadcasts.Count;

        _host.Clock.Advance(TimeSpan.FromMinutes(11));
        await _host.Run(sp => sp.GetRequiredService<IBookingMaintenanceService>().ExpireHoldsAsync());

        _host.Live.Broadcasts.Count.Should().Be(before + 1);
        _host.Live.Broadcasts.Last().Should().Be((slot.ClubId, slot.BusinessDate));
    }

    [Fact]
    public async Task Expiring_a_stale_hold_notifies_the_day_topic()
    {
        var slot = _slots[3];
        var held = await _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(_player.Id, new HoldBookingDto { SlotId = slot.Id }));
        held.Success.Should().BeTrue();
        var before = _host.Push.TopicMessages.Count;

        _host.Clock.Advance(TimeSpan.FromMinutes(11));
        await _host.Run(sp => sp.GetRequiredService<IBookingMaintenanceService>().ExpireHoldsAsync());

        _host.Push.TopicMessages.Count.Should().Be(before + 1);
        _host.Push.TopicMessages.Last().Topic.Should().Be(SlotEvents.TopicFor(slot.ClubId, slot.BusinessDate));
    }

    [Fact]
    public async Task Admin_slot_changes_notify_the_day_topic()
    {
        var slot = _slots[4];
        var before = _host.Push.TopicMessages.Count(m => m.Topic == SlotEvents.TopicFor(slot.ClubId, slot.BusinessDate));

        var updated = await _host.Run(sp => sp.GetRequiredService<ISlotService>()
            .UpdateAsync(slot.Id, new Marmah90.Services.Services.SlotService.Dtos.UpdateSlotDto { IsClosed = true }));
        updated.Success.Should().BeTrue();

        _host.Push.TopicMessages.Count(m => m.Topic == SlotEvents.TopicFor(slot.ClubId, slot.BusinessDate)).Should().Be(before + 1);
    }
}
