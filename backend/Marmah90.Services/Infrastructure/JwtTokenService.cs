using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using Marmah90.Data.Entities;
using Marmah90.Services.Abstractions;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.Tokens;

namespace Marmah90.Services.Infrastructure;

public class JwtTokenService(IOptions<JwtOptions> options, IClock clock) : IJwtTokenService
{
    private readonly JwtOptions _options = options.Value;

    public int RefreshTokenDays => _options.RefreshDays;

    public string CreateAccessToken(AppUser user)
    {
        var claims = new List<Claim>
        {
            new(JwtRegisteredClaimNames.Sub, user.Id.ToString()),
            new(ClaimTypes.NameIdentifier, user.Id.ToString()),
            new(JwtRegisteredClaimNames.Email, user.Email ?? string.Empty),
            new(ClaimTypes.Name, user.FullName),
            new(ClaimTypes.Role, user.Role.ToString()),
        };

        // The club is issued from the user row, never from client input, and only a club
        // admin has one: players and super admins belong to no single club.
        if (user.ClubId is { } clubId)
            claims.Add(new("club_id", clubId.ToString()));

        var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(_options.Key));
        var token = new JwtSecurityToken(
            _options.Issuer,
            _options.Audience,
            claims,
            notBefore: clock.UtcNow,
            expires: clock.UtcNow.AddMinutes(_options.AccessMinutes),
            signingCredentials: new SigningCredentials(key, SecurityAlgorithms.HmacSha256));

        return new JwtSecurityTokenHandler().WriteToken(token);
    }
}
