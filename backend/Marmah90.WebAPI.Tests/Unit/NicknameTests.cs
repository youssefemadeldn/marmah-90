using FluentAssertions;
using Marmah90.Data.Entities;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.Services.Services.SlotService;
using Marmah90.Services.Services.SlotService.Dtos;
using Marmah90.Services.Services.UserService;
using Marmah90.Services.Services.UserService.Dtos;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// bookedByName on the player slot DTO: the booker's nickname, the admin-typed name for walk-ins, or null.
public class NicknameTests : IAsyncLifetime
{
    private readonly TestHost _host = new();
    private List<Slot> _slots = null!;

    public async Task InitializeAsync() => _slots = await _host.GenerateTodayAsync(days: 2);
    public async Task DisposeAsync() => await _host.DisposeAsync();

    private Task<SlotProfileDto> ProfileOf(Slot slot) => _host.Run(async sp =>
    {
        var slots = await sp.GetRequiredService<ISlotService>().GetSlotsAsync(slot.BusinessDate);
        return slots.Data!.Single(s => s.Id == slot.Id);
    });

    [Fact]
    public async Task Booked_slot_shows_the_bookers_nickname()
    {
        var player = await _host.AddUserAsync("Captain", nickname: "Zizo");
        var slot = _slots[3];
        var held = await _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(player.Id, new HoldBookingDto { SlotId = slot.Id }));
        held.Success.Should().BeTrue();

        var profile = await ProfileOf(slot);
        profile.BookedByName.Should().Be("Zizo");
    }

    [Fact]
    public async Task Walk_in_booking_shows_the_admin_typed_name()
    {
        var admin = await _host.AddUserAsync("Mohsen", role: Marmah90.Data.Enums.UserRole.CLUB_ADMIN);
        var slot = _slots[3];
        var created = await _host.Run(sp => sp.GetRequiredService<IBookingService>().CreateAsync(
            new CreateAdminBookingDto { SlotId = slot.Id, CustomerName = "Walk in Hassan", CustomerPhone = "01012345678" }));
        created.Success.Should().BeTrue();

        var profile = await ProfileOf(slot);
        profile.BookedByName.Should().Be("Walk in Hassan");
    }

    [Fact]
    public async Task Booker_without_a_nickname_shows_null_so_the_app_falls_back()
    {
        var player = await _host.AddUserAsync("No Nick");
        var slot = _slots[3];
        await _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(player.Id, new HoldBookingDto { SlotId = slot.Id }));

        var profile = await ProfileOf(slot);
        profile.BookedByName.Should().BeNull();
    }

    [Fact]
    public async Task Profile_update_sets_and_clears_the_nickname()
    {
        var player = await _host.AddUserAsync("Player One");
        var set = await _host.Run(sp => sp.GetRequiredService<IUserService>().UpdateMeAsync(player.Id,
            new UpdateProfileDto { FullName = "Player One", Phone = "01012345678", Nickname = "  Mido  ", PreferredLanguage = "Ar" }));
        set.Success.Should().BeTrue();
        set.Data!.Nickname.Should().Be("Mido");

        var cleared = await _host.Run(sp => sp.GetRequiredService<IUserService>().UpdateMeAsync(player.Id,
            new UpdateProfileDto { FullName = "Player One", Phone = "01012345678", Nickname = "   ", PreferredLanguage = "Ar" }));
        cleared.Data!.Nickname.Should().BeNull();
    }
}
