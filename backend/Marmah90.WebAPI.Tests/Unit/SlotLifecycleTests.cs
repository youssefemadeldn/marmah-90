using FluentAssertions;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Services.Services.SlotService;
using Marmah90.Services.Services.SlotService.Dtos;

namespace Marmah90.WebAPI.Tests.Unit;

// The slot lifecycle is derived in one place (SlotMapper.StatusOf) and shared by every screen.
// A slot is Past only once it has ENDED; between start and end it is InProgress when booked
// and ClosedForBooking when it is not (admins can still add walk-ins until EndsAt).
public class SlotLifecycleTests
{
    private static readonly DateTime Start = new(2026, 12, 3, 13, 0, 0, DateTimeKind.Utc);   // 3:00 PM Cairo
    private static readonly DateTime End = new(2026, 12, 3, 14, 30, 0, DateTimeKind.Utc);    // 4:30 PM Cairo

    private static Slot SlotAt(DateTime start, DateTime end, bool closed = false, Booking? booking = null) => new()
    {
        Id = Guid.NewGuid(),
        BusinessDate = DateOnly.FromDateTime(start),
        StartsAt = start,
        EndsAt = end,
        Price = 200,
        IsClosed = closed,
        Bookings = booking is null ? [] : [booking],
    };

    private static Booking Confirmed() => new() { Id = Guid.NewGuid(), Status = BookingStatus.Confirmed, ConfirmedAt = Start.AddHours(-1) };

    private static Booking Held(DateTime holdExpiresAt) => new() { Id = Guid.NewGuid(), Status = BookingStatus.Held, HoldExpiresAt = holdExpiresAt };

    [Fact]
    public void Before_start_without_a_booking_is_available()
        => SlotMapper.StatusOf(SlotAt(Start, End), Start.AddMinutes(-1)).Should().Be(SlotStatus.Available);

    [Fact]
    public void Before_start_with_an_unexpired_hold_is_held()
        => SlotMapper.StatusOf(SlotAt(Start, End, booking: Held(Start.AddMinutes(5))), Start.AddMinutes(-10))
            .Should().Be(SlotStatus.Held);

    [Fact]
    public void Before_start_with_an_expired_hold_is_available()
        => SlotMapper.StatusOf(SlotAt(Start, End, booking: Held(Start.AddMinutes(-1))), Start)
            .Should().NotBe(SlotStatus.Held);

    [Fact]
    public void Before_start_with_a_confirmed_booking_is_booked()
        => SlotMapper.StatusOf(SlotAt(Start, End, booking: Confirmed()), Start.AddMinutes(-1)).Should().Be(SlotStatus.Booked);

    [Fact]
    public void Exactly_at_start_a_booked_slot_is_in_progress_not_past()
        => SlotMapper.StatusOf(SlotAt(Start, End, booking: Confirmed()), Start).Should().Be(SlotStatus.InProgress);

    [Fact]
    public void Mid_slot_a_booked_slot_is_in_progress_not_past()
        => SlotMapper.StatusOf(SlotAt(Start, End, booking: Confirmed()), Start.AddMinutes(36)).Should().Be(SlotStatus.InProgress);

    [Fact]
    public void Mid_slot_an_unbooked_slot_is_closed_for_booking_not_past()
        => SlotMapper.StatusOf(SlotAt(Start, End), Start.AddMinutes(36)).Should().Be(SlotStatus.ClosedForBooking);

    [Fact]
    public void Mid_slot_a_lingering_hold_is_treated_as_closed_for_booking()
        => SlotMapper.StatusOf(SlotAt(Start, End, booking: Held(Start.AddMinutes(10))), Start.AddMinutes(5))
            .Should().Be(SlotStatus.ClosedForBooking);

    [Fact]
    public void Exactly_at_end_the_slot_is_past_even_when_booked()
        => SlotMapper.StatusOf(SlotAt(Start, End, booking: Confirmed()), End).Should().Be(SlotStatus.Past);

    [Fact]
    public void After_end_the_slot_is_past()
        => SlotMapper.StatusOf(SlotAt(Start, End), End.AddHours(2)).Should().Be(SlotStatus.Past);

    [Fact]
    public void Closed_before_start_is_closed()
        => SlotMapper.StatusOf(SlotAt(Start, End, closed: true), Start.AddMinutes(-30)).Should().Be(SlotStatus.Closed);

    [Fact]
    public void Closed_during_the_slot_is_closed_until_it_ends()
        => SlotMapper.StatusOf(SlotAt(Start, End, closed: true), Start.AddMinutes(36)).Should().Be(SlotStatus.Closed);

    [Fact]
    public void Closed_wins_nothing_once_the_slot_has_ended()
        => SlotMapper.StatusOf(SlotAt(Start, End, closed: true), End.AddMinutes(1)).Should().Be(SlotStatus.Past);
}
