using System.Text.RegularExpressions;
using FluentAssertions;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

/// <summary>
/// G-MEDIA-06's second half: nobody can set another account's photo. The first half is the key-prefix check
/// in <c>MediaService</c>, which refuses a key under someone else's prefix. This is the other half - "there
/// is no route that takes a target user id" - and it is checked against the route table rather than
/// remembered, because a route added later with a user id in it would pass every service test in the suite.
/// </summary>
public class MediaRouteShapeTests
{
    private static readonly string[] MediaSurfaces = ["/avatar", "/club/logo", "/club/cover", "/club/gallery"];

    private static readonly Regex Parameter = new(@"\{([^}]+)\}", RegexOptions.Compiled);

    [Fact]
    public void No_media_route_names_a_user()
    {
        using var host = new ApiShapeHost();

        var routes = MediaRoutes(host);

        routes.Should().NotBeEmpty("the media routes are part of the API and this test would be vacuous without them");
        routes.Should().OnlyContain(t => Parameters(t).All(p => p.StartsWith("assetId", StringComparison.OrdinalIgnoreCase)),
            "a media route may name a picture's own id, which the handler checks against the caller's club, and "
            + "nothing else: a user id in the template is a route that could set someone else's photo");
    }

    [Fact]
    public void The_avatar_routes_are_the_callers_own()
    {
        using var host = new ApiShapeHost();

        var avatarRoutes = MediaRoutes(host).Where(t => t.Contains("/avatar", StringComparison.OrdinalIgnoreCase)).ToList();

        avatarRoutes.Should().NotBeEmpty("the player and staff photo routes are part of the API");
        avatarRoutes.Should().OnlyContain(t => t.Contains("/me/avatar", StringComparison.OrdinalIgnoreCase),
            "the photo routes are the caller's own, taken from the token");
        avatarRoutes.Should().OnlyContain(t => Parameters(t).Count == 0,
            "an avatar route that takes an id is a route that could take somebody else's");
    }

    private static List<string> MediaRoutes(ApiShapeHost host) =>
        host.Services.GetRequiredService<EndpointDataSource>().Endpoints
            .OfType<RouteEndpoint>()
            .Select(e => e.RoutePattern.RawText ?? string.Empty)
            .Where(t => MediaSurfaces.Any(s => t.Contains(s, StringComparison.OrdinalIgnoreCase)))
            .Distinct()
            .ToList();

    /// <summary>The template's own parameters, without the API version token, which every route carries.</summary>
    private static List<string> Parameters(string template) =>
        Parameter.Matches(template)
            .Select(m => m.Groups[1].Value)
            .Where(p => !p.StartsWith("version", StringComparison.OrdinalIgnoreCase))
            .ToList();
}
