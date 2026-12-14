using FluentAssertions;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Services.AnnouncementService;
using Marmah90.Services.Services.AnnouncementService.Dtos;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.Services.Services.SettingsService;
using Marmah90.Services.Services.SlotService;
using Marmah90.Services.Services.SlotService.Dtos;
using Marmah90.Services.Services.UserService;
using Marmah90.Services.Services.UserService.Dtos;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// One case per admin surface: a club admin of the launch club asking for a second club's row gets
// not-found, never the row and never a 500. The club comes from the request context, which is what
// the middleware sets from the token.
public class ClubAdminIsolationTests
{
    private static async Task<T> AsClub<T>(TestHost host, Guid clubId, Func<IServiceProvider, Task<T>> call)
        => await host.Run(sp =>
        {
            var context = sp.GetRequiredService<IClubContext>();
            context.SetClub(clubId);
            context.SetCrossTenant(false);
            return call(sp);
        });

    private static async Task<(TestHost Host, Slot Theirs, Booking TheirBooking, Announcement TheirAnnouncement)>
        SeedAsync()
    {
        var host = new TestHost();
        var slots = await host.GenerateTodayAsync(days: 1);
        await SecondClub.AddAsync(host);
        var theirSlot = await SecondClub.AddSlotAsync(host, slots[0].BusinessDate, new TimeOnly(20, 0), 300m);

        var player = await host.AddUserAsync("Their Player");
        var booking = new Booking
        {
            Id = Guid.NewGuid(), SlotId = theirSlot.Id, ClubId = SecondClub.ClubId, UserId = player.Id,
            CustomerName = player.FullName, CustomerPhone = player.PhoneNumber!, Status = BookingStatus.Confirmed,
            PriceAtBooking = 300m, CreatedAt = DateTime.UtcNow, ConfirmedAt = DateTime.UtcNow,
        };
        var announcement = new Announcement
        {
            Id = Guid.NewGuid(), ClubId = SecondClub.ClubId, Title = "Theirs", Body = "Theirs",
            CreatedByUserId = Guid.NewGuid(), CreatedAt = DateTime.UtcNow,
        };
        await using (var scope = host.Root.CreateAsyncScope())
        {
            scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
            var db = scope.ServiceProvider.GetRequiredService<Marmah90.Data.Contexts.Marmah90DbContext>();
            db.Bookings.Add(booking);
            db.Announcements.Add(announcement);
            await db.SaveChangesAsync();
        }
        return (host, theirSlot, booking, announcement);
    }

    [Fact]
    public async Task A_slot_of_another_club_cannot_be_updated_or_deleted()
    {
        var (host, theirSlot, _, _) = await SeedAsync();
        await using var _h = host;

        var update = await AsClub(host, LaunchTenant.ClubId, sp =>
            sp.GetRequiredService<ISlotService>().UpdateAsync(theirSlot.Id, new UpdateSlotDto { Price = 1m }));
        update.Success.Should().BeFalse();
        update.StatusCode.Should().Be(404);

        var delete = await AsClub(host, LaunchTenant.ClubId, sp =>
            sp.GetRequiredService<ISlotService>().DeleteAsync(theirSlot.Id));
        delete.Success.Should().BeFalse();
        delete.StatusCode.Should().Be(404);
    }

    [Fact]
    public async Task A_booking_of_another_club_cannot_be_read_or_cancelled()
    {
        var (host, _, theirBooking, _) = await SeedAsync();
        await using var _h = host;
        var admin = Guid.NewGuid();

        var read = await AsClub(host, LaunchTenant.ClubId, sp =>
            sp.GetRequiredService<IBookingService>().GetAdminAsync(theirBooking.Id));
        read.Success.Should().BeFalse();
        read.StatusCode.Should().Be(404);

        var cancel = await AsClub(host, LaunchTenant.ClubId, sp =>
            sp.GetRequiredService<IBookingService>().AdminCancelAsync(admin, theirBooking.Id,
                new CancelBookingDto { Reason = "no" }));
        cancel.Success.Should().BeFalse();
        cancel.StatusCode.Should().Be(404);
    }

    [Fact]
    public async Task An_announcement_of_another_club_cannot_be_cancelled()
    {
        var (host, _, _, theirAnnouncement) = await SeedAsync();
        await using var _h = host;

        var cancel = await AsClub(host, LaunchTenant.ClubId, sp =>
            sp.GetRequiredService<IAnnouncementService>().CancelAsync(theirAnnouncement.Id));
        cancel.Success.Should().BeFalse();
        cancel.StatusCode.Should().Be(404);
    }

    [Fact]
    public async Task Another_clubs_player_cannot_be_blocked()
    {
        var (host, _, theirBooking, _) = await SeedAsync();
        await using var _h = host;

        var block = await AsClub(host, LaunchTenant.ClubId, sp =>
            sp.GetRequiredService<IUserService>().BlockAsync(theirBooking.UserId!.Value,
                new BlockUserDto { IsBlocked = true }));
        block.Success.Should().BeFalse();
        block.StatusCode.Should().Be(404);
    }

    [Fact]
    public async Task Settings_are_the_request_clubs_own_row()
    {
        var (host, _, _, _) = await SeedAsync();
        await using var _h = host;

        var ours = await AsClub(host, LaunchTenant.ClubId, sp =>
            sp.GetRequiredService<ISettingsService>().GetAsync());
        ours.Success.Should().BeTrue();
        ours.Data!.ContactPhone.Should().Be(LaunchTenant.ContactPhone);

        var theirs = await AsClub(host, SecondClub.ClubId, sp =>
            sp.GetRequiredService<ISettingsService>().GetAsync());
        theirs.Success.Should().BeTrue();
        theirs.Data!.ContactPhone.Should().Be("01000000000");
    }
}
