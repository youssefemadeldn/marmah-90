using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.WebAPI.Helpers;
using Microsoft.Extensions.Options;

namespace Marmah90.WebAPI.Middleware;

/// <summary>
/// Sets the club the rest of the request answers for, before anything queries.
///
/// The club comes from the token's club_id claim, never from the path, the query or the body.
/// A club admin request is scoped to its own club. A player request, a super admin request and
/// an anonymous request read across clubs: a player's bookings span clubs, and a club-only
/// filter would hide their own bookings at every club but one.
///
/// The launch club stays in the context for the cross-tenant case, because the legacy player
/// endpoints resolve to it (design 6.5) and services read the settings row through the context.
/// </summary>
public sealed class TenancyMiddleware(RequestDelegate next)
{
    public async Task InvokeAsync(HttpContext context, IClubContext clubContext, IOptions<TenancyOptions> options)
    {
        var clubId = context.User.GetClubId();
        var isClubAdmin = clubId is not null && context.User.GetRole() == UserRole.CLUB_ADMIN;

        clubContext.SetClub(isClubAdmin ? clubId!.Value : clubId ?? options.Value.LaunchClubId);
        clubContext.SetCrossTenant(!isClubAdmin);
        await next(context);
    }
}
