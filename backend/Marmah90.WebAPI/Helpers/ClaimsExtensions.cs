using System.Security.Claims;
using Marmah90.Data.Enums;

namespace Marmah90.WebAPI.Helpers;

public static class ClaimsExtensions
{
    public const string ClubIdClaim = "club_id";

    public static Guid GetUserId(this ClaimsPrincipal user)
        => Guid.Parse(user.FindFirstValue(ClaimTypes.NameIdentifier)
                      ?? throw new InvalidOperationException("Authenticated user has no id claim."));

    // Null for a player and for a super admin, who belong to no single club.
    public static Guid? GetClubId(this ClaimsPrincipal user)
        => Guid.TryParse(user.FindFirstValue(ClubIdClaim), out var clubId) ? clubId : null;

    public static UserRole? GetRole(this ClaimsPrincipal user)
        => Enum.TryParse<UserRole>(user.FindFirstValue(ClaimTypes.Role), out var role) ? role : null;
}
