using Marmah90.Services.Infrastructure;

namespace Marmah90.WebAPI.Tests.Unit;

/// <summary>
/// The resolver is what lets the bucket move to its own domain without a data migration, so the shapes
/// it must get right are: a row written on the old host, a row written on the new one, a bare key, and
/// everything that is not ours. The host is configuration here, which is also how it is tested while the
/// real custom hostname still answers 403.
/// </summary>
public class MediaUrlResolverTests
{
    private const string OldHost = "https://pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev";
    private const string NewHost = "https://media.test-host.example";

    [Fact]
    public void A_row_written_on_the_old_host_draws_from_the_new_one()
    {
        var resolver = new MediaUrlResolver(NewHost);

        var resolved = resolver.Resolve($"{OldHost}/clubs/3f7c-logo.jpg");

        Assert.Equal($"{NewHost}/clubs/3f7c-logo.jpg", resolved);
    }

    [Fact]
    public void A_row_written_on_the_new_host_is_left_alone()
    {
        var resolver = new MediaUrlResolver(NewHost);

        var resolved = resolver.Resolve($"{NewHost}/clubs/3f7c-logo.jpg");

        Assert.Equal($"{NewHost}/clubs/3f7c-logo.jpg", resolved);
    }

    [Fact]
    public void A_bare_key_is_composed_against_the_current_base()
    {
        var resolver = new MediaUrlResolver(NewHost);

        Assert.Equal($"{NewHost}/users/abc-avatar.webp", resolver.Resolve("users/abc-avatar.webp"));
        Assert.Equal($"{NewHost}/clubs/abc-logo.webp", resolver.Resolve("/clubs/abc-logo.webp"));
    }

    [Fact]
    public void A_value_it_does_not_recognise_passes_through_untouched()
    {
        var resolver = new MediaUrlResolver(NewHost);

        // The disk store's path, a URL someone typed into the portal, and a foreign host that happens to
        // carry a media-looking path.
        Assert.Equal("/uploads/clubs/old.jpg", resolver.Resolve("/uploads/clubs/old.jpg"));
        Assert.Equal("https://cdn.example.com/brand/logo.svg", resolver.Resolve("https://cdn.example.com/brand/logo.svg"));
        Assert.Equal("https://elsewhere.example/clubs/x.jpg", resolver.Resolve("https://elsewhere.example/clubs/x.jpg"));
        Assert.Equal("not a url at all", resolver.Resolve("not a url at all"));
        Assert.Null(resolver.Resolve(null));
        Assert.Equal(string.Empty, resolver.Resolve(string.Empty));
    }

    [Fact]
    public void With_no_base_configured_every_value_passes_through()
    {
        // Production has no bucket settings, and the disk provider has no public base. Neither may have a
        // URL invented for it.
        var resolver = new MediaUrlResolver(null);

        Assert.Equal("users/abc-avatar.webp", resolver.Resolve("users/abc-avatar.webp"));
        Assert.Equal($"{OldHost}/clubs/x.jpg", resolver.Resolve($"{OldHost}/clubs/x.jpg"));
    }
}
