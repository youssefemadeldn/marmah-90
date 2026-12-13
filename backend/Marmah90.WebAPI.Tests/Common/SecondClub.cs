using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Common;

/// <summary>
/// A second club, so a test can prove that two clubs stay apart. It has its own pitch and its own
/// settings row, because a club without them cannot be booked or configured.
/// </summary>
internal static class SecondClub
{
    public static readonly Guid ClubId = Guid.Parse("9c2d4e60-1111-4222-8333-444455556601");
    public static readonly Guid PitchId = Guid.Parse("9c2d4e60-1111-4222-8333-444455556602");

    public static async Task<Guid> AddAsync(TestHost host, Action<PitchSettings>? configure = null)
    {
        await using var scope = host.Root.CreateAsyncScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();

        db.Clubs.Add(new Club { Id = ClubId, Name = "Second Club", Status = ClubStatus.ACTIVE });
        db.Pitches.Add(new Pitch { Id = PitchId, ClubId = ClubId, Name = "Second pitch" });

        var settings = new PitchSettings
        {
            Id = Guid.NewGuid(),
            ClubId = ClubId,
            Name = "Second Club",
            ContactPhone = "01000000000",
        };
        configure?.Invoke(settings);
        db.PitchSettings.Add(settings);

        await db.SaveChangesAsync();
        return ClubId;
    }

    /// <summary>Seeds one slot for the second club's pitch and returns it.</summary>
    public static async Task<Slot> AddSlotAsync(TestHost host, DateOnly date, TimeOnly localStart, decimal price)
    {
        await using var scope = host.Root.CreateAsyncScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();

        var settings = await db.PitchSettings.FirstAsync(x => x.ClubId == ClubId);
        var zone = Marmah90.Services.Helper.PitchClock.Zone(settings);
        var startsAt = Marmah90.Services.Helper.PitchClock.LocalToUtc(date, localStart, zone);

        var slot = new Slot
        {
            Id = Guid.NewGuid(),
            ClubId = ClubId,
            PitchId = PitchId,
            BusinessDate = date,
            StartsAt = startsAt,
            EndsAt = startsAt.AddMinutes(settings.SlotMinutes),
            Price = price,
        };
        db.Slots.Add(slot);
        await db.SaveChangesAsync();
        return slot;
    }
}
