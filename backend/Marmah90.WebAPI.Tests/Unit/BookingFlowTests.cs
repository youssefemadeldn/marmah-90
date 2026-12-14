using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Repositories;
using Marmah90.Repository.Specifications.Paginated;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.Services.Services.SettingsService;
using Marmah90.Services.Services.SettingsService.Dtos;
using Marmah90.Services.Services.SlotService;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

public class BookingFlowTests : IAsyncLifetime
{
    private readonly TestHost _host = new();
    private AppUser _player = null!;
    private AppUser _admin = null!;
    private List<Slot> _slots = null!;

    public async Task InitializeAsync()
    {
        _player = await _host.AddUserAsync("Player One");
        _admin = await _host.AddUserAsync("Mostafa", UserRole.CLUB_ADMIN);
        _slots = await _host.GenerateTodayAsync(days: 16);
    }

    public async Task DisposeAsync() => await _host.DisposeAsync();

    private Task<ServiceResult<BookingDetailsDto>> Hold(Guid userId, Slot slot) => _host.Run(sp =>
        sp.GetRequiredService<IBookingService>().HoldAsync(userId, new HoldBookingDto { SlotId = slot.Id }));

    private Task<ServiceResult<BookingDetailsDto>> Confirm(Guid userId, Guid id) => _host.Run(sp =>
        sp.GetRequiredService<IBookingService>().ConfirmAsync(userId, id));

    private Task<ServiceResult<BookingDetailsDto>> Cancel(Guid userId, Guid id) => _host.Run(sp =>
        sp.GetRequiredService<IBookingService>().CancelAsync(userId, id));

    private async Task SetSettings(Action<PitchSettings> change)
    {
        using var scope = _host.Scope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var settings = await db.PitchSettings.FirstAsync();
        change(settings);
        await db.SaveChangesAsync();
    }

    [Fact]
    public async Task Day_has_seven_back_to_back_slots_and_the_last_one_is_midnight_to_one_thirty()
    {
        var today = _slots.Where(s => s.BusinessDate == _slots[0].BusinessDate).ToList();
        today.Should().HaveCount(7);

        var zone = TimeZoneInfo.FindSystemTimeZoneById("Africa/Cairo");
        var local = today.Select(s => PitchClock.ToLocal(s.StartsAt, zone).ToString("HH:mm")).ToList();
        local.Should().Equal("15:00", "16:30", "18:00", "19:30", "21:00", "22:30", "00:00");
        PitchClock.ToLocal(today[^1].EndsAt, zone).ToString("HH:mm").Should().Be("01:30");
        today.Zip(today.Skip(1)).Should().OnlyContain(p => p.First.EndsAt == p.Second.StartsAt);
    }

    [Fact]
    public async Task Generation_is_idempotent()
    {
        var before = _slots.Count;
        var again = await _host.GenerateTodayAsync(days: 16);
        again.Should().HaveCount(before);
    }

    [Fact]
    public async Task Last_slot_of_the_day_shows_as_available_to_players()
    {
        var date = _slots[0].BusinessDate;
        var result = await _host.Run(sp => sp.GetRequiredService<ISlotService>().GetSlotsAsync(date));
        result.Data!.Last().Status.ToString().Should().Be("Available");
    }

    [Fact]
    public async Task Hold_then_confirm_books_the_slot()
    {
        var slot = _slots[2];
        var held = await Hold(_player.Id, slot);
        held.Success.Should().BeTrue();
        held.Data!.Status.Should().Be("Held");
        held.Data.HoldExpiresAt.Should().Be(_host.Clock.UtcNow.AddMinutes(10));

        var confirmed = await Confirm(_player.Id, held.Data.Id);
        confirmed.Data!.Status.Should().Be("Confirmed");
    }

    [Fact]
    public async Task A_players_booking_names_the_club_it_is_with()
    {
        // A player can book at more than one club, so a card that does not name its club is a card
        // they cannot place. The list the app reads is the one that has to carry it.
        var slot = _slots[3];
        var held = await Hold(_player.Id, slot);
        await Confirm(_player.Id, held.Data!.Id);

        var mine = await _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .GetMineAsync(_player.Id, true, new PaginationSpecification()));

        mine.Success.Should().BeTrue();
        var booking = mine.Data!.Items.Single(b => b.Id == held.Data.Id);
        booking.ClubName.Should().NotBeNullOrWhiteSpace();
        using var scope = _host.Scope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var club = await db.Clubs.FirstAsync(c => c.Id == slot.ClubId);
        booking.ClubName.Should().Be(club.Name);
    }

    [Fact]
    public async Task Confirm_after_the_timer_returns_HOLD_EXPIRED_and_frees_the_slot()
    {
        var held = await Hold(_player.Id, _slots[2]);
        _host.Clock.Advance(TimeSpan.FromMinutes(10) + TimeSpan.FromSeconds(1));

        var late = await Confirm(_player.Id, held.Data!.Id);
        late.ErrorCode.Should().Be(ErrorCodes.HoldExpired);

        var other = await _host.AddUserAsync("Player Two");
        (await Hold(other.Id, _slots[2])).Success.Should().BeTrue();
    }

    [Fact]
    public async Task Stale_hold_does_not_block_a_new_hold_even_before_the_job_runs()
    {
        await Hold(_player.Id, _slots[3]);
        _host.Clock.Advance(TimeSpan.FromMinutes(11));

        var other = await _host.AddUserAsync("Player Two");
        (await Hold(other.Id, _slots[3])).Success.Should().BeTrue();
    }

    [Fact]
    public async Task Hold_expiry_job_flips_expired_holds()
    {
        await Hold(_player.Id, _slots[3]);
        _host.Clock.Advance(TimeSpan.FromMinutes(11));

        var count = await _host.Run(sp => sp.GetRequiredService<IBookingMaintenanceService>().ExpireHoldsAsync());
        count.Should().Be(1);

        using var scope = _host.Scope();
        var booking = await scope.ServiceProvider.GetRequiredService<Marmah90DbContext>().Bookings.SingleAsync();
        booking.Status.Should().Be(BookingStatus.Expired);
    }

    [Fact]
    public async Task Second_player_cannot_take_a_held_slot()
    {
        await Hold(_player.Id, _slots[2]);
        var other = await _host.AddUserAsync("Player Two");

        var result = await Hold(other.Id, _slots[2]);
        result.ErrorCode.Should().Be(ErrorCodes.SlotNotAvailable);
    }

    [Fact]
    public async Task Database_refuses_two_active_bookings_on_one_slot()
    {
        using var scope = _host.Scope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var uow = scope.ServiceProvider.GetRequiredService<IUnitOfWork>();
        var slot = _slots[4];

        foreach (var status in new[] { BookingStatus.Held, BookingStatus.Confirmed })
            db.Bookings.Add(new Booking
            {
                Id = Guid.NewGuid(), SlotId = slot.Id, ClubId = slot.ClubId, Status = status,
                CustomerName = "x", CustomerPhone = "1",
            });

        var act = () => uow.SaveChangesAsync();
        await act.Should().ThrowAsync<UniqueConstraintViolationException>();
    }

    [Fact]
    public async Task Player_can_cancel_a_confirmed_booking_inside_ten_minutes_of_the_hold()
    {
        var held = await Hold(_player.Id, _slots[2]);
        await Confirm(_player.Id, held.Data!.Id);
        _host.Clock.Advance(TimeSpan.FromMinutes(9));

        var result = await Cancel(_player.Id, held.Data.Id);
        result.Data!.Status.Should().Be("Cancelled");
        result.Data.CancelledBy.Should().Be("Player");
    }

    [Fact]
    public async Task Player_cancel_after_ten_minutes_is_refused_with_CANCEL_WINDOW_CLOSED()
    {
        // Settings say the hold can last 30 minutes here, so a late confirm is still valid but the cancel window is shut.
        await SetSettings(s => s.HoldMinutes = 30);
        var held = await Hold(_player.Id, _slots[2]);
        _host.Clock.Advance(TimeSpan.FromMinutes(11));
        (await Confirm(_player.Id, held.Data!.Id)).Success.Should().BeTrue();

        var result = await Cancel(_player.Id, held.Data.Id);
        result.ErrorCode.Should().Be(ErrorCodes.CancelWindowClosed);
    }

    [Fact]
    public async Task Held_booking_can_always_be_cancelled_while_the_hold_is_alive()
    {
        var held = await Hold(_player.Id, _slots[2]);
        _host.Clock.Advance(TimeSpan.FromMinutes(9));
        (await Cancel(_player.Id, held.Data!.Id)).Success.Should().BeTrue();
    }

    [Fact]
    public async Task Player_cancel_before_the_slot_starts_still_works_inside_the_window()
    {
        var slot = _slots[3]; // 19:30 Cairo: held at 19:25, cancelled at 19:28
        _host.Clock.UtcNow = slot.StartsAt.AddMinutes(-5);
        var held = await Hold(_player.Id, slot);
        (await Confirm(_player.Id, held.Data!.Id)).Success.Should().BeTrue();
        _host.Clock.Advance(TimeSpan.FromMinutes(3));

        var result = await Cancel(_player.Id, held.Data.Id);
        result.Success.Should().BeTrue();
        result.Data!.Status.Should().Be("Cancelled");
        result.Data.CancelledBy.Should().Be("Player");
    }

    [Fact]
    public async Task Player_cancel_after_the_slot_starts_is_refused_with_CANCEL_SLOT_STARTED()
    {
        // The reported case: held at 19:25 for the 19:30 slot, cancelled at 19:31 with the 10-minute window still open.
        var slot = _slots[3];
        _host.Clock.UtcNow = slot.StartsAt.AddMinutes(-5);
        var held = await Hold(_player.Id, slot);
        (await Confirm(_player.Id, held.Data!.Id)).Success.Should().BeTrue();
        _host.Clock.Advance(TimeSpan.FromMinutes(6));

        var result = await Cancel(_player.Id, held.Data.Id);
        result.Success.Should().BeFalse();
        result.ErrorCode.Should().Be(ErrorCodes.CancelSlotStarted);
        result.StatusCode.Should().Be(409);
        result.Message.Should().Contain("started");

        var stillBooked = await _host.Run(sp => sp.GetRequiredService<IBookingService>().GetAsync(_player.Id, held.Data.Id));
        stillBooked.Data!.Status.Should().Be("Confirmed");
    }

    [Fact]
    public async Task Player_cancel_after_the_slot_starts_is_refused_even_when_the_window_is_closed()
    {
        // 20 minutes after the hold: past the start and past the 10-minute window, so the slot-start refusal wins.
        var slot = _slots[3];
        _host.Clock.UtcNow = slot.StartsAt.AddMinutes(-5);
        var held = await Hold(_player.Id, slot);
        (await Confirm(_player.Id, held.Data!.Id)).Success.Should().BeTrue();
        _host.Clock.Advance(TimeSpan.FromMinutes(20));

        var result = await Cancel(_player.Id, held.Data.Id);
        result.ErrorCode.Should().Be(ErrorCodes.CancelSlotStarted);
    }

    [Fact]
    public async Task Admin_cancel_still_succeeds_after_the_slot_starts()
    {
        var slot = _slots[3];
        _host.Clock.UtcNow = slot.StartsAt.AddMinutes(-5);
        var held = await Hold(_player.Id, slot);
        (await Confirm(_player.Id, held.Data!.Id)).Success.Should().BeTrue();
        _host.Clock.Advance(TimeSpan.FromMinutes(10)); // 19:40, the slot is under way

        var result = await _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .AdminCancelAsync(_admin.Id, held.Data.Id, new CancelBookingDto { Reason = "Called to cancel" }));

        result.Success.Should().BeTrue();
        result.Data!.Status.Should().Be("Cancelled");
        result.Data.CancelledBy.Should().Be("Admin");
        result.Data.CancelReason.Should().Be("Called to cancel");
    }

    [Fact]
    public async Task Admin_can_cancel_any_time_with_a_reason()
    {
        var held = await Hold(_player.Id, _slots[2]);
        await Confirm(_player.Id, held.Data!.Id);
        _host.Clock.Advance(TimeSpan.FromHours(5));

        var result = await _host.Run(sp => sp.GetRequiredService<IBookingService>()
            .AdminCancelAsync(_admin.Id, held.Data.Id, new CancelBookingDto { Reason = "Called to cancel" }));

        result.Data!.Status.Should().Be("Cancelled");
        result.Data.CancelledBy.Should().Be("Admin");
        result.Data.CancelReason.Should().Be("Called to cancel");

        var mine = await _host.Run(sp => sp.GetRequiredService<IBookingService>().GetAsync(_player.Id, held.Data.Id));
        mine.Data!.CancelledBy.Should().Be("Admin");
    }

    [Fact]
    public async Task Only_one_active_hold_per_player_by_default()
    {
        await Hold(_player.Id, _slots[2]);
        (await Hold(_player.Id, _slots[3])).ErrorCode.Should().Be(ErrorCodes.ActiveHoldExists);
    }

    [Fact]
    public async Task Max_three_upcoming_bookings_by_default()
    {
        for (var i = 0; i < 3; i++)
        {
            var held = await Hold(_player.Id, _slots[i + 1]);
            await Confirm(_player.Id, held.Data!.Id);
        }

        (await Hold(_player.Id, _slots[5])).ErrorCode.Should().Be(ErrorCodes.BookingLimitReached);
    }

    [Fact]
    public async Task Booking_window_blocks_dates_beyond_fourteen_days()
    {
        var far = _slots.First(s => s.BusinessDate == _slots[0].BusinessDate.AddDays(15));
        (await Hold(_player.Id, far)).ErrorCode.Should().Be(ErrorCodes.BookingWindowExceeded);
    }

    [Fact]
    public async Task Limits_switched_off_allow_more_bookings()
    {
        await SetSettings(s =>
        {
            s.BookingWindowDays = null;
            s.MaxActiveHoldsPerPlayer = null;
            s.MaxUpcomingBookingsPerPlayer = null;
        });

        for (var i = 0; i < 5; i++)
            (await Hold(_player.Id, _slots[i + 1])).Success.Should().BeTrue();

        var far = _slots.First(s => s.BusinessDate == _slots[0].BusinessDate.AddDays(15));
        (await Hold(_player.Id, far)).Success.Should().BeTrue();
    }

    [Fact]
    public async Task Admin_bookings_ignore_player_limits_and_take_the_slot()
    {
        var result = await _host.Run(sp => sp.GetRequiredService<IBookingService>().CreateAsync(
            new CreateAdminBookingDto { SlotId = _slots[2].Id, CustomerName = "Walk in", CustomerPhone = "01012345678" }));

        result.Data!.Status.Should().Be("Confirmed");
        result.Data.CustomerPhone.Should().Be("+201012345678");
        (await Hold(_player.Id, _slots[2])).ErrorCode.Should().Be(ErrorCodes.SlotNotAvailable);
    }

    [Fact]
    public async Task Blocked_player_cannot_hold()
    {
        // A club admin can only reach a player who has booked with the club, so the fixture books
        // one first; that rule has its own test in AdminUserScopeTests.
        var held = await Hold(_player.Id, _slots[0]);
        (await Confirm(_player.Id, held.Data!.Id)).Success.Should().BeTrue();

        await _host.Run(sp => sp.GetRequiredService<Marmah90.Services.Services.UserService.IUserService>()
            .BlockAsync(_player.Id, new Marmah90.Services.Services.UserService.Dtos.BlockUserDto { IsBlocked = true }));

        (await Hold(_player.Id, _slots[2])).ErrorCode.Should().Be(ErrorCodes.UserBlocked);
    }

    [Fact]
    public async Task Reminder_is_sent_once_for_a_confirmed_booking_inside_the_window()
    {
        using (var scope = _host.Scope())
        {
            scope.ServiceProvider.GetRequiredService<Marmah90DbContext>().DeviceTokens.Add(new DeviceToken
            {
                Id = Guid.NewGuid(), UserId = _player.Id, FcmToken = "token-1", Platform = DevicePlatform.Android,
            });
            await scope.ServiceProvider.GetRequiredService<Marmah90DbContext>().SaveChangesAsync();
        }

        var held = await Hold(_player.Id, _slots[0]);
        await Confirm(_player.Id, held.Data!.Id);

        // First slot starts at 13:00 UTC. The reminder goes out 60 minutes before.
        _host.Clock.UtcNow = new DateTime(2026, 12, 5, 11, 30, 0, DateTimeKind.Utc);
        var maintenance = (IServiceProvider sp) => sp.GetRequiredService<IBookingMaintenanceService>().SendRemindersAsync();

        _host.Clock.UtcNow = new DateTime(2026, 12, 5, 11, 59, 0, DateTimeKind.Utc);
        (await _host.Run(maintenance)).Should().Be(0);

        _host.Clock.UtcNow = new DateTime(2026, 12, 5, 12, 5, 0, DateTimeKind.Utc);
        (await _host.Run(maintenance)).Should().Be(1);
        (await _host.Run(maintenance)).Should().Be(0);
        _host.Push.Sent.Should().HaveCount(1);
    }

    [Fact]
    public async Task Cancelled_booking_gets_no_reminder()
    {
        using (var scope = _host.Scope())
        {
            var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
            db.DeviceTokens.Add(new DeviceToken { Id = Guid.NewGuid(), UserId = _player.Id, FcmToken = "token-1", Platform = DevicePlatform.Ios });
            await db.SaveChangesAsync();
        }

        var held = await Hold(_player.Id, _slots[0]);
        await Confirm(_player.Id, held.Data!.Id);
        await Cancel(_player.Id, held.Data.Id);

        _host.Clock.UtcNow = new DateTime(2026, 12, 5, 12, 5, 0, DateTimeKind.Utc);
        (await _host.Run(sp => sp.GetRequiredService<IBookingMaintenanceService>().SendRemindersAsync())).Should().Be(0);
    }

    [Fact]
    public async Task Price_change_never_touches_an_existing_booking()
    {
        var held = await Hold(_player.Id, _slots[2]);
        await Confirm(_player.Id, held.Data!.Id);
        var priceBefore = held.Data.Price;

        await _host.Run(sp => sp.GetRequiredService<ISlotService>().UpdateAsync(_slots[2].Id,
            new Marmah90.Services.Services.SlotService.Dtos.UpdateSlotDto { Price = 999 }));

        var again = await _host.Run(sp => sp.GetRequiredService<IBookingService>().GetAsync(_player.Id, held.Data.Id));
        again.Data!.Price.Should().Be(priceBefore);
    }

    [Fact]
    public async Task Slot_with_active_booking_cannot_change_time_or_be_deleted()
    {
        await Hold(_player.Id, _slots[2]);

        var update = await _host.Run(sp => sp.GetRequiredService<ISlotService>().UpdateAsync(_slots[2].Id,
            new Marmah90.Services.Services.SlotService.Dtos.UpdateSlotDto { StartsAt = _slots[2].StartsAt.AddMinutes(5) }));
        update.ErrorCode.Should().Be(ErrorCodes.SlotHasActiveBooking);

        var delete = await _host.Run(sp => sp.GetRequiredService<ISlotService>().DeleteAsync(_slots[2].Id));
        delete.ErrorCode.Should().Be(ErrorCodes.SlotHasActiveBooking);
    }

    [Fact]
    public async Task Settings_update_round_trips()
    {
        var current = (await _host.Run(sp => sp.GetRequiredService<ISettingsService>().GetAsync())).Data!;
        var result = await _host.Run(sp => sp.GetRequiredService<ISettingsService>().UpdateAsync(new UpdateSettingsDto
        {
            OpenTime = "15:00", CloseTime = "02:00", SlotMinutes = 90, DefaultPrice = 220,
            HoldMinutes = 10, ContactPhone = current.ContactPhone, ReminderMinutesBefore = 45, PlayerCancelMinutes = 10,
            BookingWindowDays = null, MaxActiveHoldsPerPlayer = 1, MaxUpcomingBookingsPerPlayer = 3,
        }));

        result.Data!.DefaultPrice.Should().Be(220);
        result.Data.BookingWindowDays.Should().BeNull();
        result.Data.ReminderMinutesBefore.Should().Be(45);
    }
}
