using System.Threading.RateLimiting;
using Microsoft.AspNetCore.RateLimiting;

namespace Marmah90.WebAPI.Extensions;

public static class RateLimitingExtension
{
    public const string AuthPolicy = "auth";

    public static IServiceCollection AddRateLimiting(this IServiceCollection services, IConfiguration configuration)
    {
        var authLimit = configuration.GetValue("RateLimiting:AuthPermitLimit", 5);
        var authWindow = configuration.GetValue("RateLimiting:AuthWindowSeconds", 60);
        var generalLimit = configuration.GetValue("RateLimiting:GeneralPermitLimit", 120);
        var generalWindow = configuration.GetValue("RateLimiting:GeneralWindowSeconds", 60);

        services.AddRateLimiter(options =>
        {
            options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;

            options.GlobalLimiter = PartitionedRateLimiter.Create<HttpContext, string>(context =>
                RateLimitPartition.GetFixedWindowLimiter(
                    context.Connection.RemoteIpAddress?.ToString() ?? "unknown",
                    _ => new FixedWindowRateLimiterOptions
                    {
                        PermitLimit = generalLimit,
                        Window = TimeSpan.FromSeconds(generalWindow),
                    }));

            options.AddPolicy(AuthPolicy, context =>
                RateLimitPartition.GetFixedWindowLimiter(
                    context.Connection.RemoteIpAddress?.ToString() ?? "unknown",
                    _ => new FixedWindowRateLimiterOptions
                    {
                        PermitLimit = authLimit,
                        Window = TimeSpan.FromSeconds(authWindow),
                    }));
        });

        return services;
    }
}
