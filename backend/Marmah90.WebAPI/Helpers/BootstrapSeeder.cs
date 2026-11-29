using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Services.Helper;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Marmah90.WebAPI.Helpers;

// Real data the app needs in every environment: the single settings row and the admin accounts.
// Admin accounts get no password. Each admin sets one through the forgot-password flow.
public static class BootstrapSeeder
{
    public static async Task SeedAsync(IServiceProvider services, IConfiguration configuration, ILogger logger, bool isDevelopment = false)
    {
        var context = services.GetRequiredService<Marmah90DbContext>();
        var userManager = services.GetRequiredService<UserManager<AppUser>>();

        if (!await context.PitchSettings.AnyAsync())
        {
            context.PitchSettings.Add(new PitchSettings { Id = Guid.NewGuid(), NameAr = "مرمى 90" });
            await context.SaveChangesAsync();
        }

        var admins = configuration.GetSection("SeedAdmins").Get<List<SeedAdmin>>() ?? [];
        if (admins.Count == 0)
            logger.LogWarning("No SeedAdmins configured. No admin account will exist until some are added.");

        foreach (var admin in admins.Where(a => !string.IsNullOrWhiteSpace(a.Email)))
        {
            if (await userManager.FindByEmailAsync(admin.Email) is not null) continue;

            var user = new AppUser
            {
                Id = Guid.NewGuid(),
                UserName = admin.Email,
                Email = admin.Email,
                EmailConfirmed = true,
                FullName = admin.FullName,
                PhoneNumber = PhoneNormalizer.Normalize(admin.Phone ?? string.Empty),
                Role = UserRole.Admin,
                PreferredLanguage = AppLanguage.Ar,
            };

            // Development only: lets the first run work before email (Resend) is set up.
            // Production admins always set their password through forgot-password.
            var result = isDevelopment && !string.IsNullOrWhiteSpace(admin.Password)
                ? await userManager.CreateAsync(user, admin.Password)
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
    }
}
