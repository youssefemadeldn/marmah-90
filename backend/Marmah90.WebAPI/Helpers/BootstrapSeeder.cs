using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Services.Helper;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Marmah90.WebAPI.Helpers;

// Real data the app needs in every environment: the single settings row and the admin accounts.
// Admin accounts get no password unless SeedAdmins:N:Password is set (one-time initial password).
// Otherwise each admin sets one through the forgot-password flow.
public static class BootstrapSeeder
{
    public static async Task SeedAsync(IServiceProvider services, IConfiguration configuration, ILogger logger, bool isDevelopment = false)
    {
        var context = services.GetRequiredService<Marmah90DbContext>();
        var userManager = services.GetRequiredService<UserManager<AppUser>>();

        // The seeder is one of the few places that has to look at every club, so it reads
        // cross-tenant: a club-scoped context would see no rows and seed a duplicate every start.
        services.GetRequiredService<IClubContext>().SetCrossTenant(true);

        if (!await context.Clubs.AnyAsync(x => x.Id == LaunchTenant.ClubId))
        {
            var now = DateTime.UtcNow;
            context.Clubs.Add(new Club
            {
                Id = LaunchTenant.ClubId,
                Name = LaunchTenant.Name,
                NameAr = LaunchTenant.NameAr,
                ContactPhone = LaunchTenant.ContactPhone,
                Status = ClubStatus.ACTIVE,
                CreatedAt = now,
                UpdatedAt = now,
            });
            await context.SaveChangesAsync();
            logger.LogInformation("Seeded the launch club {ClubId}", LaunchTenant.ClubId);
        }

        if (!await context.Pitches.AnyAsync(x => x.Id == LaunchTenant.PitchId))
        {
            context.Pitches.Add(new Pitch
            {
                Id = LaunchTenant.PitchId,
                ClubId = LaunchTenant.ClubId,
                CreatedAt = DateTime.UtcNow,
            });
            await context.SaveChangesAsync();
            logger.LogInformation("Seeded the launch pitch {PitchId}", LaunchTenant.PitchId);
        }

        if (!await context.PitchSettings.AnyAsync(x => x.ClubId == LaunchTenant.ClubId))
        {
            // The phone is data now, not a default compiled into the entity; the venue name lives
            // on the club row.
            context.PitchSettings.Add(new PitchSettings
            {
                Id = Guid.NewGuid(),
                ClubId = LaunchTenant.ClubId,
                ContactPhone = LaunchTenant.ContactPhone,
            });
            await context.SaveChangesAsync();
        }

        var admins = configuration.GetSection("SeedAdmins").Get<List<SeedAdmin>>() ?? [];
        if (admins.Count == 0)
            logger.LogWarning("No SeedAdmins configured. No admin account will exist until some are added.");

        foreach (var admin in admins.Where(a => !string.IsNullOrWhiteSpace(a.Email)))
        {
            var hasPassword = !string.IsNullOrWhiteSpace(admin.Password);
            // A platform admin is a role, not a club: it is created with no club and never given one.
            var wantsSuperAdmin = string.Equals(admin.Role, nameof(UserRole.SUPER_ADMIN), StringComparison.OrdinalIgnoreCase);
            var existing = await userManager.FindByEmailAsync(admin.Email);

            if (existing is not null)
            {
                // Every club admin belongs to the launch club. Set here as well as at creation, so
                // an admin row that predates the club gets one on the next start. A platform admin
                // is not a club admin and must keep no club: giving one a club breaks the role and
                // club constraint, which took staging down on 2026-12-14 with the API in a restart
                // loop over a seed entry for a super admin.
                if (wantsSuperAdmin && existing.Role != UserRole.SUPER_ADMIN)
                {
                    // Configured as a platform admin but the row is not one: promote it, because a
                    // login that the configuration promises and the database refuses is worse than
                    // either state on its own.
                    existing.Role = UserRole.SUPER_ADMIN;
                    existing.ClubId = null;
                    await context.SaveChangesAsync();
                    logger.LogInformation("Admin {Name} promoted to SUPER_ADMIN by configuration", admin.FullName);
                }

                if (!wantsSuperAdmin && existing.Role == UserRole.CLUB_ADMIN && existing.ClubId != LaunchTenant.ClubId)
                {
                    existing.ClubId = LaunchTenant.ClubId;
                    await context.SaveChangesAsync();
                }

                // One-time initial password: only for an admin that has no password yet. Never overwrites a password.
                // Set SeedAdmins__N__Password, start once, then remove the variable.
                if (hasPassword && !await userManager.HasPasswordAsync(existing))
                {
                    var add = await userManager.AddPasswordAsync(existing, admin.Password!);
                    if (add.Succeeded) logger.LogInformation("Initial password set for admin {Name}", admin.FullName);
                    else logger.LogError("Could not set initial password for admin {Name}: {Errors}", admin.FullName,
                        string.Join(", ", add.Errors.Select(e => e.Code)));
                }
                continue;
            }

            var user = new AppUser
            {
                Id = Guid.NewGuid(),
                UserName = admin.Email,
                Email = admin.Email,
                EmailConfirmed = true,
                FullName = admin.FullName,
                PhoneNumber = PhoneNormalizer.Normalize(admin.Phone ?? string.Empty),
                Role = wantsSuperAdmin ? UserRole.SUPER_ADMIN : UserRole.CLUB_ADMIN,
                ClubId = wantsSuperAdmin ? null : LaunchTenant.ClubId,
                PreferredLanguage = AppLanguage.Ar,
            };

            var result = hasPassword
                ? await userManager.CreateAsync(user, admin.Password!)
                : await userManager.CreateAsync(user);

            if (!result.Succeeded)
                logger.LogError("Could not seed admin {Name}: {Errors}", admin.FullName,
                    string.Join(", ", result.Errors.Select(e => e.Code)));
        }
    }

    private sealed class SeedAdmin
    {
        public string FullName { get; set; } = string.Empty;
        public string Email { get; set; } = string.Empty;
        public string? Phone { get; set; }
        public string? Password { get; set; }

        /// "CLUB_ADMIN" (the default) or "SUPER_ADMIN". A platform admin belongs to no club.
        public string? Role { get; set; }
    }
}
