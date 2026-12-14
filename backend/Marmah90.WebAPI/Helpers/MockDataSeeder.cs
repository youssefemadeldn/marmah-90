using Bogus;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Services.Helper;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Services.SlotService;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Marmah90.WebAPI.Helpers;

// Development only. Never call this outside an IsDevelopment() check.
public static class MockDataSeeder
{
    public const string DevPassword = "Dev-Passw0rd";

    public static async Task SeedAsync(IServiceProvider services)
    {
        var context = services.GetRequiredService<Marmah90DbContext>();
        services.GetRequiredService<IClubContext>().SetCrossTenant(true);
        await SeedSlotsAsync(services);
        var players = await SeedPlayersAsync(services, context);
        await SeedBookingsAsync(context, services.GetRequiredService<IClock>(), players);
    }

    private static async Task SeedSlotsAsync(IServiceProvider services)
    {
        var context = services.GetRequiredService<Marmah90DbContext>();
        if (await context.Slots.AnyAsync()) return;

        var settings = await context.PitchSettings.FirstAsync(x => x.ClubId == LaunchTenant.ClubId);
        var pitch = await context.Pitches.FirstOrDefaultAsync(x => x.ClubId == LaunchTenant.ClubId && x.IsActive);
        if (pitch is null) return;
        var today = PitchClock.TodayBusinessDate(services.GetRequiredService<IClock>().UtcNow, settings);
        await services.GetRequiredService<ISlotService>().EnsureGeneratedAsync(pitch.Id, today, today.AddDays(21));
    }

    private static async Task<List<AppUser>> SeedPlayersAsync(IServiceProvider services, Marmah90DbContext context)
    {
        if (await context.Users.AnyAsync(u => u.Role == UserRole.PLAYER))
            return await context.Users.Where(u => u.Role == UserRole.PLAYER).ToListAsync();

        var userManager = services.GetRequiredService<UserManager<AppUser>>();
        var faker = new Faker("en") { Random = new Randomizer(90) };
        var players = new List<AppUser>();

        for (var i = 0; i < 30; i++)
        {
            var user = new AppUser
            {
                Id = Guid.NewGuid(),
                FullName = faker.Name.FullName(),
                Email = $"player{i + 1}@example.test",
                UserName = $"player{i + 1}@example.test",
                EmailConfirmed = true,
                PhoneNumber = "+2010" + faker.Random.Number(10000000, 99999999),
                Role = UserRole.PLAYER,
                PreferredLanguage = i % 2 == 0 ? AppLanguage.Ar : AppLanguage.En,
            };

            // Edge cases: a 100 character name, a blocked player.
            if (i == 0) user.FullName = new string('م', 100);
            if (i == 1) user.IsBlocked = true;

            await userManager.CreateAsync(user, DevPassword);
            players.Add(user);
        }

        return players;
    }

    private static async Task SeedBookingsAsync(Marmah90DbContext context, IClock clock, List<AppUser> players)
    {
        if (await context.Bookings.AnyAsync()) return;

        var now = clock.UtcNow;
        var slots = await context.Slots.Where(s => s.StartsAt > now).OrderBy(s => s.StartsAt).Take(40).ToListAsync();
        var faker = new Faker("en") { Random = new Randomizer(91) };
        var active = players.Where(p => !p.IsBlocked).ToList();

        for (var i = 0; i < slots.Count; i++)
        {
            var slot = slots[i];
            var player = active[i % active.Count];
            var booking = new Booking
            {
                Id = Guid.NewGuid(),
                SlotId = slot.Id,
                ClubId = slot.ClubId,
                UserId = player.Id,
                CustomerName = player.FullName,
                CustomerPhone = player.PhoneNumber ?? string.Empty,
                PriceAtBooking = slot.Price,
                CreatedAt = now.AddHours(-faker.Random.Number(1, 72)),
            };

            switch (i % 8)
            {
                case 0 or 1 or 2:
                    booking.Status = BookingStatus.Confirmed;
                    booking.ConfirmedAt = booking.CreatedAt.AddMinutes(2);
                    break;
                case 3:
                    booking.Status = BookingStatus.Held;
                    booking.CreatedAt = now.AddMinutes(-3);
                    booking.HoldExpiresAt = now.AddMinutes(7);
                    break;
                case 4:
                    booking.Status = BookingStatus.Expired;
                    booking.CancelledBy = CancelledBy.System;
                    booking.CancelledAt = booking.CreatedAt.AddMinutes(10);
                    break;
                case 5:
                    booking.Status = BookingStatus.Cancelled;
                    booking.CancelledBy = CancelledBy.Player;
                    booking.CancelledAt = booking.CreatedAt.AddMinutes(4);
                    break;
                case 6:
                    booking.Status = BookingStatus.Cancelled;
                    booking.CancelledBy = CancelledBy.Admin;
                    booking.CancelledAt = booking.CreatedAt.AddHours(3);
                    booking.CancelReason = "Player called to cancel";
                    break;
                default:
                    booking.Status = BookingStatus.Confirmed;
                    booking.UserId = null;
                    booking.CreatedByAdmin = true;
                    booking.CustomerName = faker.Name.FullName();
                    booking.CustomerPhone = "+2011" + faker.Random.Number(10000000, 99999999);
                    booking.ConfirmedAt = booking.CreatedAt;
                    break;
            }

            context.Bookings.Add(booking);
        }

        // Edge case: a closed slot with no booking, and a slot priced at zero.
        if (slots.Count > 20)
        {
            slots[^1].IsClosed = true;
            slots[^2].Price = 0;
        }

        await context.SaveChangesAsync();
    }
}
