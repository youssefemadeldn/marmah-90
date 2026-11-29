using System.Security.Claims;

namespace Marmah90.WebAPI.Helpers;

public static class ClaimsExtensions
{
    public static Guid GetUserId(this ClaimsPrincipal user)
        => Guid.Parse(user.FindFirstValue(ClaimTypes.NameIdentifier)
                      ?? throw new InvalidOperationException("Authenticated user has no id claim."));
}
