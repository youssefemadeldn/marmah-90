using System.Security.Claims;
using System.Text;
using Marmah90.Data.Contexts;
using Marmah90.Data.Enums;
using Marmah90.Data.Entities;
using Marmah90.Services.Infrastructure;
using Marmah90.WebAPI.Helpers;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Identity;
using Microsoft.IdentityModel.Tokens;

namespace Marmah90.WebAPI.Extensions;

public static class IdentityServiceExtension
{
    public static IServiceCollection AddIdentityService(this IServiceCollection services, IConfiguration configuration)
    {
        services.AddIdentityCore<AppUser>(options =>
            {
                options.User.RequireUniqueEmail = true;
                options.Password.RequiredLength = 8;
                options.Password.RequireDigit = false;
                options.Password.RequireLowercase = false;
                options.Password.RequireUppercase = false;
                options.Password.RequireNonAlphanumeric = false;
                options.Lockout.MaxFailedAccessAttempts = 5;
                options.Lockout.DefaultLockoutTimeSpan = TimeSpan.FromMinutes(15);
                options.Lockout.AllowedForNewUsers = true;
            })
            .AddEntityFrameworkStores<Marmah90DbContext>()
            .AddTokenProvider<DataProtectorTokenProvider<AppUser>>(TokenOptions.DefaultProvider);

        var jwt = configuration.GetSection(JwtOptions.Section).Get<JwtOptions>() ?? new JwtOptions();
        if (jwt.Key.Length < 32)
            throw new InvalidOperationException(
                "Jwt:Key must be at least 32 characters. Set it with user-secrets or an environment variable.");

        services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
            .AddJwtBearer(options =>
            {
                options.TokenValidationParameters = new TokenValidationParameters
                {
                    ValidateIssuer = true,
                    ValidIssuer = jwt.Issuer,
                    ValidateAudience = true,
                    ValidAudience = jwt.Audience,
                    ValidateIssuerSigningKey = true,
                    IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwt.Key)),
                    ValidateLifetime = true,
                    ClockSkew = TimeSpan.FromSeconds(30),
                    NameClaimType = ClaimTypes.Name,
                    RoleClaimType = ClaimTypes.Role,
                };
                // SignalR clients cannot set headers on the WebSocket handshake, so the hub
                // accepts the token as a query parameter on its own path only.
                options.Events = new JwtBearerEvents
                {
                    OnMessageReceived = context =>
                    {
                        var accessToken = context.Request.Query["access_token"];
                        if (!string.IsNullOrEmpty(accessToken) && context.HttpContext.Request.Path.StartsWithSegments("/hubs/slots"))
                            context.Token = accessToken;
                        return Task.CompletedTask;
                    },
                };
            });

        services.AddAuthorizationBuilder()
            // A club admin is a role and a club. The policy fails closed: a token without
            // the claim is refused, not treated as "no club to scope to".
            .AddPolicy(Policies.ClubAdmin, p => p
                .RequireRole(nameof(UserRole.CLUB_ADMIN))
                .RequireClaim(ClaimsExtensions.ClubIdClaim))
            .AddPolicy(Policies.SuperAdmin, p => p.RequireRole(nameof(UserRole.SUPER_ADMIN)));

        return services;
    }
}

public static class Policies
{
    public const string ClubAdmin = "ClubAdmin";
    public const string SuperAdmin = "SuperAdmin";
}
