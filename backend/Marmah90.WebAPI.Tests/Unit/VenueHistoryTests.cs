using System.Reflection;
using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.Services.Services.UserService;
using Marmah90.Services.Services.VenueHistoryService;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// The venue's own record of a booking: the slot, the day and the price, and nothing
// about the person who booked it. It is what keeps the venue's numbers when a player
// deletes their account.
public class VenueHistoryTests : IAsyncLifetime
{
    private readonly TestHost _host = new();

    public Task InitializeAsync() => Task.CompletedTask;
    public async Task DisposeAsync() => await _host.DisposeAsync();

    private static VenueBookingRecord Record(DateOnly date, decimal price, BookingStatus status, DateTime now) => new()
    {
        Id = Guid.NewGuid(),
        ClubId = LaunchTenant.ClubId,
        BookingId = Guid.NewGuid(),
        SlotId = Guid.NewGuid(),
        BusinessDate = date,
        StartsAt = now,
        EndsAt = now.AddMinutes(90),
        Price = price,
        Status = status,
        RecordedAt = now,
        UpdatedAt = now,
    };

    private Task<ServiceResult<BookingDetailsDto>> Hold(Guid userId, Guid slotId) =>
        _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(userId, new HoldBookingDto { SlotId = slotId }));

    private Task<ServiceResult<BookingDetailsDto>> Confirm(Guid userId, Guid bookingId) =>
        _host.Run(sp => sp.GetRequiredService<IBookingService>().ConfirmAsync(userId, bookingId));

    [Fact]
    public async Task A_booking_that_is_confirmed_and_then_cancelled_is_one_record_that_ends_cancelled()
    {
        var admin = await _host.AddUserAsync(name: "Admin", role: UserRole.CLUB_ADMIN);
        var player = await _host.AddUserAsync(name: "Player One");
        var slots = await _host.GenerateTodayAsync();

        var held = await Hold(player.Id, slots[0].Id);
        held.Success.Should().BeTrue(held.Message);
        (await Confirm(player.Id, held.Data!.Id)).Success.Should().BeTrue();
        var cancelled = await _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .AdminCancelAsync(admin.Id, held.Data!.Id, new CancelBookingDto { Reason = "Called to cancel" }));
        cancelled.Success.Should().BeTrue(cancelled.Message);

        await using var scope = _host.Root.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var records = await db.VenueBookingRecords
            .Where(r => r.BookingId == held.Data!.Id)
            .ToListAsync();

        records.Should().HaveCount(1,
            "a booking is one record whatever happens to it, never one row per change");
        records[0].Status.Should().Be(BookingStatus.Cancelled);
        records[0].Price.Should().Be(slots[0].Price);
        records[0].BusinessDate.Should().Be(slots[0].BusinessDate);
        records[0].StartsAt.Should().Be(slots[0].StartsAt);
        records[0].EndsAt.Should().Be(slots[0].EndsAt);
        records[0].CreatedByAdmin.Should().BeFalse();
    }

    [Fact]
    public async Task An_admin_walk_in_booking_is_recorded_as_the_venues_own()
    {
        var slots = await _host.GenerateTodayAsync();
        var created = await _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .CreateAsync(new CreateAdminBookingDto
            {
                SlotId = slots[0].Id,
                CustomerName = "Walk In",
                CustomerPhone = "+201000000001",
            }));
        created.Success.Should().BeTrue(created.Message);

        await using var scope = _host.Root.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var record = await db.VenueBookingRecords.SingleAsync(r => r.BookingId == created.Data!.Id);

        record.Status.Should().Be(BookingStatus.Confirmed);
        record.CreatedByAdmin.Should().BeTrue();
        record.Price.Should().Be(slots[0].Price);
    }

    [Fact]
    public async Task Deleting_the_account_drops_the_personal_booking_and_keeps_the_venue_record()
    {
        var player = await _host.AddUserAsync(name: "Player One");
        var slots = await _host.GenerateTodayAsync();
        var held = await Hold(player.Id, slots[0].Id);
        held.Success.Should().BeTrue(held.Message);
        (await Confirm(player.Id, held.Data!.Id)).Success.Should().BeTrue();
        var bookingId = held.Data!.Id;

        var deleted = await _host.Run(sp => sp.GetRequiredService<IUserService>().DeleteMeAsync(player.Id));
        deleted.Success.Should().BeTrue(deleted.Message);

        await using var scope = _host.Root.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        (await db.Bookings.CountAsync(b => b.Id == bookingId)).Should().Be(0,
            "the personal booking row is deleted with the account");
        var record = await db.VenueBookingRecords.SingleAsync(r => r.BookingId == bookingId);
        record.Status.Should().Be(BookingStatus.Confirmed);
        record.Price.Should().Be(slots[0].Price);
        record.BusinessDate.Should().Be(slots[0].BusinessDate);
    }

    [Fact]
    public void The_record_holds_nothing_about_a_person()
    {
        var properties = typeof(VenueBookingRecord)
            .GetProperties(BindingFlags.Public | BindingFlags.Instance)
            .Select(p => p.Name)
            .OrderBy(n => n, StringComparer.Ordinal)
            .ToArray();

        properties.Should().Equal(
            new[]
            {
                // ClubId is the tenant key the record counts towards: a foreign key to Clubs,
                // which are never deleted, so it does not point at a person either.
                "BookingId", "BusinessDate", "ClubId", "CreatedByAdmin", "EndsAt", "Id", "Price",
                "RecordedAt", "SlotId", "StartsAt", "Status", "UpdatedAt",
            }.OrderBy(n => n, StringComparer.Ordinal),
            "this list is the whole record: a new column is a decision about personal data, " +
            "not something to add quietly");

        typeof(VenueBookingRecord).GetProperties()
            .Should().NotContain(p => p.PropertyType == typeof(string),
                "a free-text column is exactly where a name would creep back in");
        typeof(VenueBookingRecord).GetProperties()
            .Should().NotContain(p => p.PropertyType == typeof(AppUser) || p.PropertyType == typeof(Booking),
                "the record must not point at a person or at the personal booking row");
    }

    [Fact]
    public async Task The_venue_numbers_come_from_the_record_and_cancelled_bookings_are_not_revenue()
    {
        var date = new DateOnly(2026, 12, 5);
        var now = _host.Clock.UtcNow;
        await using (var scope = _host.Root.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
            db.VenueBookingRecords.AddRange(
                Record(date, 200m, BookingStatus.Confirmed, now),
                Record(date, 150m, BookingStatus.Confirmed, now),
                Record(date, 300m, BookingStatus.Cancelled, now),
                Record(date, 100m, BookingStatus.Expired, now));
            await db.SaveChangesAsync();
        }

        var summary = await _host.Run(sp =>
            sp.GetRequiredService<IVenueHistoryService>().GetSummaryAsync(date, date));

        summary.Success.Should().BeTrue(summary.Message);
        summary.Data!.Booked.Should().Be(2);
        summary.Data.Cancelled.Should().Be(1);
        summary.Data.Expired.Should().Be(1);
        summary.Data.Total.Should().Be(4);
        summary.Data.Revenue.Should().Be(350m, "only the bookings that stood are money");
        summary.Data.Days.Should().ContainSingle().Which.Date.Should().Be(date);
    }

    [Fact]
    public async Task The_venue_numbers_do_not_drop_when_a_player_deletes_their_account()
    {
        var player = await _host.AddUserAsync(name: "Player One");
        var slots = await _host.GenerateTodayAsync();
        var held = await Hold(player.Id, slots[0].Id);
        (await Confirm(player.Id, held.Data!.Id)).Success.Should().BeTrue();
        var date = slots[0].BusinessDate;

        var before = await _host.Run(sp =>
            sp.GetRequiredService<IVenueHistoryService>().GetSummaryAsync(date, date));
        (await _host.Run(sp => sp.GetRequiredService<IUserService>().DeleteMeAsync(player.Id)))
            .Success.Should().BeTrue();
        var after = await _host.Run(sp =>
            sp.GetRequiredService<IVenueHistoryService>().GetSummaryAsync(date, date));

        before.Data!.Booked.Should().Be(1);
        after.Data!.Booked.Should().Be(1, "the venue's count comes from the record, not from the booking row");
        after.Data.Revenue.Should().Be(before.Data.Revenue);
    }
}
