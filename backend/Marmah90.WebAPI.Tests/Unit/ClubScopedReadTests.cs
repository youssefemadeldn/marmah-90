using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// The global filters are the isolation layer: a query written without a club predicate still
// cannot return another club's rows.
public class ClubScopedReadTests
{
    private static readonly Guid ClubA = Guid.NewGuid();
    private static readonly Guid ClubB = Guid.NewGuid();

    private static async Task SeedTwoClubsAsync(TestHost host)
    {
        await using var scope = host.Root.CreateAsyncScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();

        var pitchA = new Pitch { Id = Guid.NewGuid(), ClubId = ClubA, Name = "A pitch" };
        var pitchB = new Pitch { Id = Guid.NewGuid(), ClubId = ClubB, Name = "B pitch" };
        db.Clubs.AddRange(
            new Club { Id = ClubA, Name = "Club A", Status = ClubStatus.ACTIVE },
            new Club { Id = ClubB, Name = "Club B", Status = ClubStatus.ACTIVE });
        db.Pitches.AddRange(pitchA, pitchB);

        db.PitchSettings.AddRange(
            new PitchSettings { Id = Guid.NewGuid(), ClubId = ClubA, Name = "A", ContactPhone = "1" },
            new PitchSettings { Id = Guid.NewGuid(), ClubId = ClubB, Name = "B", ContactPhone = "2" });

        var slotA = new Slot
        {
            Id = Guid.NewGuid(), ClubId = ClubA, PitchId = pitchA.Id, BusinessDate = new DateOnly(2026, 12, 5),
            StartsAt = new DateTime(2026, 12, 5, 18, 0, 0, DateTimeKind.Utc),
            EndsAt = new DateTime(2026, 12, 5, 19, 30, 0, DateTimeKind.Utc), Price = 200m,
        };
        var slotB = new Slot
        {
            Id = Guid.NewGuid(), ClubId = ClubB, PitchId = pitchB.Id, BusinessDate = new DateOnly(2026, 12, 5),
            // A different start time until M3 drops the global unique index on StartsAt; the
            // per-pitch uniqueness test covers the same-time case.
            StartsAt = new DateTime(2026, 12, 5, 20, 0, 0, DateTimeKind.Utc),
            EndsAt = new DateTime(2026, 12, 5, 21, 30, 0, DateTimeKind.Utc), Price = 300m,
        };
        db.Slots.AddRange(slotA, slotB);

        db.Bookings.AddRange(
            new Booking
            {
                Id = Guid.NewGuid(), SlotId = slotA.Id, Slot = slotA, ClubId = ClubA, CustomerName = "A customer",
                CustomerPhone = "1", Status = BookingStatus.Confirmed, PriceAtBooking = 200m,
            },
            new Booking
            {
                Id = Guid.NewGuid(), SlotId = slotB.Id, Slot = slotB, ClubId = ClubB, CustomerName = "B customer",
                CustomerPhone = "2", Status = BookingStatus.Confirmed, PriceAtBooking = 300m,
            });

        db.Announcements.AddRange(
            new Announcement
            {
                Id = Guid.NewGuid(), ClubId = ClubA, Title = "A", Body = "A", TitleAr = "أ", BodyAr = "أ",
                Status = AnnouncementStatus.Sent, ScheduledFor = new DateTime(2026, 12, 1, 0, 0, 0, DateTimeKind.Utc),
                CreatedAt = new DateTime(2026, 12, 1, 0, 0, 0, DateTimeKind.Utc),
            },
            new Announcement
            {
                Id = Guid.NewGuid(), ClubId = ClubB, Title = "B", Body = "B", TitleAr = "ب", BodyAr = "ب",
                Status = AnnouncementStatus.Sent, ScheduledFor = new DateTime(2026, 12, 1, 0, 0, 0, DateTimeKind.Utc),
                CreatedAt = new DateTime(2026, 12, 1, 0, 0, 0, DateTimeKind.Utc),
            });

        // The venue history records are written by the context on save, one per booking, so they
        // are not seeded here. Each one has to carry the club of the slot it came from.
        await db.SaveChangesAsync();
    }

    [Fact]
    public async Task A_club_scoped_read_returns_only_that_clubs_rows()
    {
        await using var host = new TestHost();
        await SeedTwoClubsAsync(host);

        await using var scope = host.Root.CreateAsyncScope();
        var context = scope.ServiceProvider.GetRequiredService<IClubContext>();
        context.SetClub(ClubA);
        context.SetCrossTenant(false);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();

        (await db.Pitches.Select(x => x.ClubId).ToListAsync()).Should().Equal(ClubA);
        (await db.PitchSettings.Select(x => x.ClubId).ToListAsync()).Should().Equal(ClubA);
        (await db.Slots.Select(x => x.ClubId).ToListAsync()).Should().Equal(ClubA);
        (await db.Bookings.Select(x => x.ClubId).ToListAsync()).Should().Equal(ClubA);
        (await db.Announcements.Select(x => x.ClubId).ToListAsync()).Should().Equal(ClubA);
        (await db.VenueBookingRecords.Select(x => x.ClubId).ToListAsync()).Should().Equal(ClubA);
    }

    [Fact]
    public async Task A_cross_tenant_read_sees_every_club()
    {
        await using var host = new TestHost();
        await SeedTwoClubsAsync(host);

        await using var scope = host.Root.CreateAsyncScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();

        (await db.Slots.Select(x => x.ClubId).ToListAsync()).Should().BeEquivalentTo([ClubA, ClubB]);
        (await db.Bookings.Select(x => x.ClubId).ToListAsync()).Should().BeEquivalentTo([ClubA, ClubB]);
    }

    [Fact]
    public async Task A_scope_with_no_club_and_no_cross_tenant_reads_nothing()
    {
        await using var host = new TestHost();
        await SeedTwoClubsAsync(host);

        await using var scope = host.Root.CreateAsyncScope();
        var context = scope.ServiceProvider.GetRequiredService<IClubContext>();
        context.SetClub(Guid.Empty);
        context.SetCrossTenant(false);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();

        (await db.Slots.CountAsync()).Should().Be(0);
        (await db.Bookings.CountAsync()).Should().Be(0);
    }
}
