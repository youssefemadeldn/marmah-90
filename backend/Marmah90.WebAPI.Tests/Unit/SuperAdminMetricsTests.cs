using FluentAssertions;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Services.SuperAdminService;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// The portal's totals: computed from the tables, per club and across the platform, and read
// cross-tenant because a super admin acts across clubs.
public class SuperAdminMetricsTests
{
    [Fact]
    public async Task The_totals_count_each_clubs_bookings_slots_and_players()
    {
        await using var host = new TestHost();
        var ours = await host.AddUserAsync("Ours");
        var theirs = await host.AddUserAsync("Theirs");
        var slots = await host.GenerateTodayAsync(days: 1);
        await SecondClub.AddAsync(host);
        var theirSlot = await SecondClub.AddSlotAsync(host, slots[0].BusinessDate, new TimeOnly(20, 0), 300m);

        await using (var scope = host.Root.CreateAsyncScope())
        {
            scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
            var db = scope.ServiceProvider.GetRequiredService<Marmah90.Data.Contexts.Marmah90DbContext>();
            db.Bookings.AddRange(
                new Booking
                {
                    Id = Guid.NewGuid(), SlotId = slots[0].Id, ClubId = LaunchTenant.ClubId, UserId = ours.Id,
                    CustomerName = ours.FullName, CustomerPhone = ours.PhoneNumber!, Status = BookingStatus.Confirmed,
                    PriceAtBooking = 200m, CreatedAt = DateTime.UtcNow, ConfirmedAt = DateTime.UtcNow,
                },
                new Booking
                {
                    Id = Guid.NewGuid(), SlotId = theirSlot.Id, ClubId = SecondClub.ClubId, UserId = theirs.Id,
                    CustomerName = theirs.FullName, CustomerPhone = theirs.PhoneNumber!, Status = BookingStatus.Confirmed,
                    PriceAtBooking = 300m, CreatedAt = DateTime.UtcNow, ConfirmedAt = DateTime.UtcNow,
                },
                new Booking
                {
                    Id = Guid.NewGuid(), SlotId = theirSlot.Id, ClubId = SecondClub.ClubId, UserId = null,
                    CustomerName = "Walk-in", CustomerPhone = "+201000000000", Status = BookingStatus.Cancelled,
                    PriceAtBooking = 300m, CreatedAt = DateTime.UtcNow, CancelledBy = CancelledBy.Admin,
                    CancelledAt = DateTime.UtcNow,
                });
            await db.SaveChangesAsync();
        }

        var metrics = await host.Run(sp => sp.GetRequiredService<ISuperAdminService>().GetMetricsAsync());

        metrics.Success.Should().BeTrue();
        var data = metrics.Data!;
        data.Totals.ClubsActive.Should().BeGreaterThanOrEqualTo(2);
        data.Totals.BookingsConfirmed.Should().Be(2);
        data.Totals.BookingsCancelled.Should().Be(1);
        data.Totals.PlayersWhoBooked.Should().Be(2, "a walk-in booking has no player, so it is not a player who booked");

        var launch = data.Clubs.Single(c => c.ClubId == LaunchTenant.ClubId);
        launch.BookingsConfirmed.Should().Be(1);
        launch.PlayersWhoBooked.Should().Be(1);

        var second = data.Clubs.Single(c => c.ClubId == SecondClub.ClubId);
        second.BookingsConfirmed.Should().Be(1);
        second.BookingsCancelled.Should().Be(1);
        second.PlayersWhoBooked.Should().Be(1, "the cancelled walk-in is not a player");
        second.LastBookingAt.Should().NotBeNull();
    }

    [Fact]
    public async Task A_club_with_no_bookings_reports_zero_and_no_last_booking()
    {
        await using var host = new TestHost();
        await SecondClub.AddAsync(host);

        var metrics = await host.Run(sp => sp.GetRequiredService<ISuperAdminService>().GetMetricsAsync());
        var second = metrics.Data!.Clubs.Single(c => c.ClubId == SecondClub.ClubId);

        second.BookingsConfirmed.Should().Be(0);
        second.PlayersWhoBooked.Should().Be(0);
        second.LastBookingAt.Should().BeNull();
    }
}
