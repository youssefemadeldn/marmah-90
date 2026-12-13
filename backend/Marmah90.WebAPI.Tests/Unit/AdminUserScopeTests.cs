using FluentAssertions;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Specifications.Paginated;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.Services.Services.UserService;
using Marmah90.Services.Services.UserService.Dtos;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// The admin user list is the one list in phase B that a club column cannot solve: the club admin
// sees the players who have booked with them, and nobody else. Blocking follows the same rule.
public class AdminUserScopeTests
{
    private static Task<Marmah90.Services.Helper.ServiceResult<PaginatedResultDto<UserProfileDto>>> List(
        TestHost host, Guid clubId)
        => host.Run(sp =>
        {
            var context = sp.GetRequiredService<IClubContext>();
            context.SetClub(clubId);
            context.SetCrossTenant(false);
            return sp.GetRequiredService<IUserService>()
                .ListAsync(null, new PaginationSpecification { PageIndex = 1, PageSize = 50 });
        });

    private static Task<Marmah90.Services.Helper.ServiceResult<UserProfileDto>> Block(
        TestHost host, Guid clubId, Guid userId)
        => host.Run(sp =>
        {
            var context = sp.GetRequiredService<IClubContext>();
            context.SetClub(clubId);
            context.SetCrossTenant(false);
            return sp.GetRequiredService<IUserService>()
                .BlockAsync(userId, new BlockUserDto { IsBlocked = true });
        });

    [Fact]
    public async Task The_list_holds_the_players_who_booked_at_this_club_and_not_the_ones_who_booked_elsewhere()
    {
        await using var host = new TestHost();
        var ours = await host.AddUserAsync("Ours");
        var theirs = await host.AddUserAsync("Theirs");
        var slots = await host.GenerateTodayAsync(days: 1);

        var secondClub = await SecondClub.AddAsync(host);
        var otherSlot = await SecondClub.AddSlotAsync(host, slots[0].BusinessDate, new TimeOnly(20, 0), 300m);

        (await host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(ours.Id, new HoldBookingDto { SlotId = slots[0].Id }))).Success.Should().BeTrue();
        (await host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(theirs.Id, new HoldBookingDto { SlotId = otherSlot.Id }))).Success.Should().BeTrue();

        var mine = await List(host, host.ClubId);
        mine.Data!.Items.Select(u => u.Id).Should().Contain(ours.Id);
        mine.Data.Items.Select(u => u.Id).Should().NotContain(theirs.Id);

        var other = await List(host, secondClub);
        other.Data!.Items.Select(u => u.Id).Should().Contain(theirs.Id);
        other.Data.Items.Select(u => u.Id).Should().NotContain(ours.Id);
    }

    [Fact]
    public async Task A_club_admin_cannot_block_a_player_who_never_booked_with_them()
    {
        await using var host = new TestHost();
        var ours = await host.AddUserAsync("Ours");
        var theirs = await host.AddUserAsync("Theirs");
        var slots = await host.GenerateTodayAsync(days: 1);

        var secondClub = await SecondClub.AddAsync(host);
        var otherSlot = await SecondClub.AddSlotAsync(host, slots[0].BusinessDate, new TimeOnly(20, 0), 300m);

        await host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(ours.Id, new HoldBookingDto { SlotId = slots[0].Id }));
        await host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(theirs.Id, new HoldBookingDto { SlotId = otherSlot.Id }));

        (await Block(host, host.ClubId, ours.Id)).Success.Should().BeTrue();
        (await Block(host, host.ClubId, theirs.Id)).StatusCode.Should().Be(404);
        (await Block(host, secondClub, theirs.Id)).Success.Should().BeTrue();
    }
}
