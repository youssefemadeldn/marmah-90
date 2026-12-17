using FluentValidation;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Repositories;
using Marmah90.Services.Abstractions;
using Marmah90.Services.BackgroundJobs;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Services.AnnouncementService;
using Marmah90.Services.Services.AuthService;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.DeviceService;
using Marmah90.Services.Services.ClubService;
using Marmah90.Services.Services.SettingsService;
using Marmah90.Services.Services.SuperAdminService;
using Marmah90.Services.Services.SlotService;
using Marmah90.Services.Services.UserService;
using Marmah90.Services.Services.VenueHistoryService;
using Marmah90.Services.Services.MediaService;
using Marmah90.Services.Validators;

namespace Marmah90.WebAPI.Helpers;

public static class ServiceRegistration
{
    public static IServiceCollection AddApplicationServices(this IServiceCollection services, IConfiguration configuration)
    {
        // Tenancy: which club the work belongs to. Scoped, so it is resolved before the
        // DbContext that builds its query filters from it.
        services.AddScoped<IClubContext, ClubContext>();

        // Repository
        services.AddScoped<IUnitOfWork, UnitOfWork>();
        services.AddScoped(typeof(IGenericRepository<,>), typeof(GenericRepository<,>));

        // Validation: one assembly scan for every validator
        services.AddValidatorsFromAssemblyContaining<RegisterDtoValidator>();

        // Media URLs: the host a picture draws from is configuration, not something frozen into the row
        // when it was uploaded. One resolver at the read boundary; see MediaUrlResolver.
        services.AddSingleton(MediaUrlResolver.FromConfiguration(configuration));

        // Feature services
        services.AddScoped<IAuthService, AuthService>();
        services.AddScoped<ISlotService, SlotService>();
        services.AddScoped<ISlotEvents, SlotEvents>();
        services.AddScoped<IBookingService, BookingService>();
        services.AddScoped<IBookingMaintenanceService, BookingMaintenanceService>();
        services.AddScoped<IClubService, ClubService>();
        services.AddScoped<ISuperAdminService, SuperAdminService>();
        services.AddScoped<ISettingsService, SettingsService>();
        services.AddScoped<IUserService, UserService>();
        services.AddScoped<IDeviceService, DeviceService>();
        services.AddScoped<IAnnouncementService, AnnouncementService>();
        services.AddScoped<INotificationService, NotificationService>();
        services.AddScoped<IVenueHistoryService, VenueHistoryService>();
        services.AddScoped<IMediaService, MediaService>();
        services.AddScoped<IMediaReportService, MediaReportService>();

        // Infrastructure
        services.Configure<JwtOptions>(configuration.GetSection(JwtOptions.Section));
        services.Configure<ResendOptions>(configuration.GetSection(ResendOptions.Section));
        services.Configure<AppLinkOptions>(configuration.GetSection(AppLinkOptions.Section));
        services.Configure<AnnouncementOptions>(configuration.GetSection(AnnouncementOptions.Section));
        services.Configure<FirebaseOptions>(configuration.GetSection(FirebaseOptions.Section));
        services.AddSingleton<IClock, SystemClock>();
        services.AddSingleton<IJwtTokenService, JwtTokenService>();
        services.AddHttpClient<IEmailSender, ResendEmailSender>();
        // Club logos behind the interface; which implementation is configuration, not code. Disk is
        // the default so a container with no bucket settings behaves exactly as it did before, and
        // the rollback is one variable rather than a revert.
        // The configuration goes into the container too, because the store reads its settings from it
        // and a host that builds its own container (the test host) has no ambient one.
        services.AddSingleton(configuration);
        // Media: the same provider switch decides both the logo store and the direct-upload store.
        var logoProvider = configuration["Storage:Provider"];
        if (string.IsNullOrWhiteSpace(logoProvider)
            || string.Equals(logoProvider, "disk", StringComparison.OrdinalIgnoreCase))
            services.AddSingleton<IClubLogoStore, DiskClubLogoStore>();
        else if (string.Equals(logoProvider, "r2", StringComparison.OrdinalIgnoreCase))
            services.AddSingleton<IClubLogoStore, R2ClubLogoStore>();
        else
            throw new InvalidOperationException(
                $"Storage:Provider '{logoProvider}' is not a store this build knows. Use 'disk' or 'r2'.");

        if (string.Equals(logoProvider, "r2", StringComparison.OrdinalIgnoreCase))
            services.AddSingleton<IMediaStore, R2MediaStore>();
        else
            services.AddSingleton<IMediaStore, NoDirectUploadMediaStore>();

        var firebasePath = configuration[$"{FirebaseOptions.Section}:CredentialsPath"];
        var firebaseJson = configuration[$"{FirebaseOptions.Section}:CredentialsJson"];
        if (!string.IsNullOrWhiteSpace(firebasePath) || !string.IsNullOrWhiteSpace(firebaseJson))
            services.AddSingleton<IPushSender, FcmPushSender>();
        else
            services.AddSingleton<IPushSender, NoOpPushSender>();

        // Live slot-change broadcast; the WebAPI host overrides this with the SignalR implementation.
        services.AddSingleton<ISlotLiveBroadcaster, NoOpSlotLiveBroadcaster>();

        // Background jobs
        services.AddHostedService<HoldExpirationService>();
        services.AddHostedService<ReminderService>();
        services.AddHostedService<AnnouncementDispatchService>();
        services.AddHostedService<SlotGenerationService>();
        services.AddHostedService<MediaGracePeriodService>();

        return services;
    }
}
