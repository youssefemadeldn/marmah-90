using FluentAssertions;
using Marmah90.Data.Entities;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// The limits live on the club's settings row, so they are per club by decision: a player may hold
// one slot at each club. The count that enforces the limit takes the same club as the limit.
public class PlayerLimitsPerClubTests
{
    [Fact]
    public async Task A_hold_in_one_club_does_not_count_against_the_limit_in_another()
    {
        await using var host = new TestHost();
        var player = await host.AddUserAsync("Player One");
        var slots = await host.GenerateTodayAsync(days: 2);

        var secondClub = await SecondClub.AddAsync(host);
        var settings = await host.Run(sp =>
            sp.GetRequiredService<Marmah90.Repository.Interfaces.IUnitOfWork>().GetPitchSettingsAsync(secondClub));
        var otherSlot = await SecondClub.AddSlotAsync(host, slots[0].BusinessDate, new TimeOnly(20, 0), 300m);

        var first = await host.Run(sp =>
            sp.GetRequiredService<IBookingService>().HoldAsync(player.Id, new HoldBookingDto { SlotId = slots[0].Id }));
        first.Success.Should().BeTrue();

        // The same club again: the limit of one active hold per player per club refuses it.
        var sameClub = await host.Run(sp =>
            sp.GetRequiredService<IBookingService>().HoldAsync(player.Id, new HoldBookingDto { SlotId = slots[1].Id }));
        sameClub.ErrorCode.Should().Be(ErrorCodes.ActiveHoldExists);

        // The other club has its own limit, so the hold there is allowed.
        var otherClubHold = await host.Run(sp =>
            sp.GetRequiredService<IBookingService>().HoldAsync(player.Id, new HoldBookingDto { SlotId = otherSlot.Id }));
        otherClubHold.Success.Should().BeTrue(otherClubHold.Message);

        // And the booking carries the club of its slot, so the two counts stay separate.
        await host.Run(async sp =>
        {
            var db = sp.GetRequiredService<Marmah90.Data.Contexts.Marmah90DbContext>();
            var held = await db.Bookings.FindAsync(otherClubHold.Data!.Id);
            held!.ClubId.Should().Be(secondClub);
            return true;
        });
    }
}
