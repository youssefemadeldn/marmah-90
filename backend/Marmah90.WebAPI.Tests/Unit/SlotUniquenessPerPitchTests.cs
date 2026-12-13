using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Repositories;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// Uniqueness belongs to the pitch, not to the whole database: the old global unique index on
// StartsAt would have stopped a second pitch from ever having a slot at a time another pitch uses.
public class SlotUniquenessPerPitchTests
{
    private static async Task<Guid> AddSecondPitchAsync(TestHost host, Guid clubId)
    {
        await using var scope = host.Root.CreateAsyncScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var pitch = new Pitch { Id = Guid.NewGuid(), ClubId = clubId, Name = "Second pitch of the same club" };
        db.Pitches.Add(pitch);
        await db.SaveChangesAsync();
        return pitch.Id;
    }

    private static Slot SlotAt(Guid clubId, Guid pitchId, DateTime startsAt) => new()
    {
        Id = Guid.NewGuid(),
        ClubId = clubId,
        PitchId = pitchId,
        BusinessDate = DateOnly.FromDateTime(startsAt),
        StartsAt = startsAt,
        EndsAt = startsAt.AddMinutes(90),
        Price = 200m,
    };

    [Fact]
    public async Task The_same_start_time_on_two_pitches_of_one_club_is_allowed()
    {
        await using var host = new TestHost();
        var secondPitch = await AddSecondPitchAsync(host, host.ClubId);
        var startsAt = new DateTime(2026, 12, 5, 18, 0, 0, DateTimeKind.Utc);

        await host.Run(async sp =>
        {
            var context = sp.GetRequiredService<IClubContext>();
            context.SetClub(host.ClubId);
            context.SetCrossTenant(false);
            var db = sp.GetRequiredService<Marmah90DbContext>();
            db.Slots.Add(SlotAt(host.ClubId, LaunchTenant.PitchId, startsAt));
            db.Slots.Add(SlotAt(host.ClubId, secondPitch, startsAt));
            return await db.SaveChangesAsync();
        });

        await host.Run(async sp =>
        {
            var context = sp.GetRequiredService<IClubContext>();
            context.SetClub(host.ClubId);
            context.SetCrossTenant(false);
            var db = sp.GetRequiredService<Marmah90DbContext>();
            (await db.Slots.CountAsync(s => s.StartsAt == startsAt)).Should().Be(2);
            return true;
        });
    }

    [Fact]
    public async Task The_same_start_time_on_one_pitch_is_refused()
    {
        await using var host = new TestHost();
        var startsAt = new DateTime(2026, 12, 5, 18, 0, 0, DateTimeKind.Utc);

        var act = () => host.Run(async sp =>
        {
            var context = sp.GetRequiredService<IClubContext>();
            context.SetClub(host.ClubId);
            context.SetCrossTenant(false);
            var db = sp.GetRequiredService<Marmah90DbContext>();
            db.Slots.Add(SlotAt(host.ClubId, LaunchTenant.PitchId, startsAt));
            await db.SaveChangesAsync();
            db.Slots.Add(SlotAt(host.ClubId, LaunchTenant.PitchId, startsAt));
            return await db.SaveChangesAsync();
        });

        await act.Should().ThrowAsync<DbUpdateException>();
    }

    [Fact]
    public async Task Two_clubs_can_share_a_start_time()
    {
        await using var host = new TestHost();
        var secondClub = await SecondClub.AddAsync(host);
        var startsAt = new DateTime(2026, 12, 5, 18, 0, 0, DateTimeKind.Utc);

        await host.Run(async sp =>
        {
            var context = sp.GetRequiredService<IClubContext>();
            context.SetCrossTenant(true);
            var db = sp.GetRequiredService<Marmah90DbContext>();
            db.Slots.Add(SlotAt(host.ClubId, LaunchTenant.PitchId, startsAt));
            db.Slots.Add(SlotAt(secondClub, SecondClub.PitchId, startsAt));
            return await db.SaveChangesAsync();
        });

        await host.Run(async sp =>
        {
            var context = sp.GetRequiredService<IClubContext>();
            context.SetCrossTenant(true);
            var db = sp.GetRequiredService<Marmah90DbContext>();
            (await db.Slots.CountAsync(s => s.StartsAt == startsAt)).Should().Be(2);
            return true;
        });
    }
}
