using Marmah90.Data.Tenancy;
using Marmah90.WebAPI.Helpers;
using Microsoft.Extensions.Options;

namespace Marmah90.WebAPI.Middleware;

/// <summary>
/// Sets the club the rest of the request answers for, before anything queries.
///
/// Phase B has no club claim in the token, so the club comes from configuration and the
/// split is by route: the club admin endpoints are the club-scoped ones, and the player
/// endpoints read across clubs, because a player's bookings span clubs and a club-only
/// filter would hide their own bookings at every club but one.
///
/// Phase C replaces the route split with the club_id claim and the ClubAdmin policy, and
/// this middleware becomes the place that copies the claim into the context.
/// </summary>
public sealed class TenancyMiddleware(RequestDelegate next)
{
    public async Task InvokeAsync(HttpContext context, IClubContext clubContext, IOptions<TenancyOptions> options)
    {
        clubContext.SetClub(options.Value.LaunchClubId);
        clubContext.SetCrossTenant(!IsClubAdminRequest(context.Request.Path));
        await next(context);
    }

    // api/v{version}/admin/... is the club admin surface; everything else is a player or
    // anonymous surface and runs cross-tenant.
    private static bool IsClubAdminRequest(PathString path)
    {
        if (!path.HasValue) return false;

        var segments = path.Value!.Split('/', StringSplitOptions.RemoveEmptyEntries);
        return segments.Length >= 3
               && segments[0].Equals("api", StringComparison.OrdinalIgnoreCase)
               && segments[2].Equals("admin", StringComparison.OrdinalIgnoreCase);
    }
}
