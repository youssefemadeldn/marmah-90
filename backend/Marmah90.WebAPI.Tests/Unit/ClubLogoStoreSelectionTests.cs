using System.Security.Cryptography;
using FluentAssertions;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Infrastructure;
using Marmah90.WebAPI.Helpers;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// Which logo store the app gets is configuration, not code. Disk stays the default, so a deployment
// that has never heard of a bucket behaves exactly as it did before, and the switch is one variable.
public class ClubLogoStoreSelectionTests
{
    private static readonly byte[] Png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x01];

    private static ServiceProvider Build(params (string Key, string? Value)[] settings)
    {
        var config = new ConfigurationBuilder()
            .AddInMemoryCollection(settings.ToDictionary(s => s.Key, s => s.Value))
            .Build();
        var services = new ServiceCollection();
        services.AddLogging();
        services.AddApplicationServices(config);
        return services.BuildServiceProvider();
    }

    private static (string Key, string? Value)[] BucketSettings(string? bucket = null, string? baseUrl = null) =>
    [
        ("Storage:Provider", "r2"),
        ("Storage:R2:AccountId", "87e4371c73069a74b2c074980cb32ee0"),
        ("Storage:R2:AccessKeyId", "test-access-key"),
        ("Storage:R2:SecretAccessKey", "test-secret-key"),
        ("Storage:R2:Bucket", bucket ?? "marmah90-media-staging"),
        ("Storage:R2:PublicBaseUrl", baseUrl ?? "https://pub-test.r2.dev"),
    ];

    [Fact]
    public void With_nothing_configured_logos_are_served_from_the_disk()
    {
        using var provider = Build();

        var store = provider.GetRequiredService<IClubLogoStore>();

        store.Should().BeOfType<DiskClubLogoStore>();
        store.LocalRoot.Should().NotBeNullOrWhiteSpace();
    }

    [Fact]
    public void Provider_r2_gives_the_bucket_store_and_no_local_route()
    {
        using var provider = Build(BucketSettings());

        var store = provider.GetRequiredService<IClubLogoStore>();

        store.Should().BeOfType<R2ClubLogoStore>();
        // No local directory means the host mounts no static route, which is the point: the object
        // is served from the bucket's public URL.
        store.LocalRoot.Should().BeNull();
    }

    [Fact]
    public void An_unknown_provider_stops_the_app_instead_of_guessing()
    {
        var act = () => Build(("Storage:Provider", "s3"));

        act.Should().Throw<InvalidOperationException>()
            .WithMessage("*Storage:Provider*s3*disk*r2*");
    }

    [Fact]
    public void The_bucket_store_names_the_missing_variable_rather_than_starting_half_configured()
    {
        // The store is a singleton, so the check lands when the host resolves it at startup - which
        // Program.cs does, to decide whether to mount the static route.
        var act = () =>
        {
            using var provider = Build(
                ("Storage:Provider", "r2"),
                ("Storage:R2:AccountId", "87e4371c73069a74b2c074980cb32ee0"),
                ("Storage:R2:Bucket", "marmah90-media-staging"),
                ("Storage:R2:PublicBaseUrl", "https://pub-test.r2.dev"),
                ("Storage:R2:AccessKeyId", "test-access-key"));
            provider.GetRequiredService<IClubLogoStore>();
        };

        act.Should().Throw<InvalidOperationException>()
            .WithMessage("*Storage__R2__SecretAccessKey*");
    }

    [Fact]
    public void The_key_is_content_addressed_the_way_the_disk_file_name_is()
    {
        var clubId = Guid.NewGuid();

        var key = R2ClubLogoStore.KeyFor(clubId, Png, ".png");

        key.Should().MatchRegex($"^clubs/{clubId:N}-[0-9a-f]{{16}}\\.png$");
        // The same bytes are the same object: a re-upload does not litter the bucket, and a replaced
        // logo gets a new key instead of being overwritten under a cache that still holds the old one.
        R2ClubLogoStore.KeyFor(clubId, Png, ".png").Should().Be(key);
        R2ClubLogoStore.KeyFor(clubId, [.. Png, 0xFF], ".png").Should().NotBe(key);
        // A hash of the bytes, not of the caller's file name.
        R2ClubLogoStore.KeyFor(Guid.NewGuid(), Png, ".png").Should().NotBe(key);
    }

    [Fact]
    public void The_public_url_is_the_bucket_base_and_the_key()
    {
        using var provider = Build(BucketSettings(baseUrl: "https://pub-test.r2.dev/"));

        var store = (R2ClubLogoStore)provider.GetRequiredService<IClubLogoStore>();

        store.UrlFor("clubs/abc.png").Should().Be("https://pub-test.r2.dev/clubs/abc.png");
        store.UrlFor("/clubs/abc.png").Should().Be("https://pub-test.r2.dev/clubs/abc.png");
    }

    [Fact]
    public void The_key_is_a_hash_of_the_bytes_not_of_the_name_they_arrived_under()
    {
        var bytes = new byte[] { 1, 2, 3 };
        var expected = Convert.ToHexString(SHA256.HashData(bytes))[..16].ToLowerInvariant();

        R2ClubLogoStore.KeyFor(Guid.Empty, bytes, "jpg").Should().Be($"clubs/{Guid.Empty:N}-{expected}.jpg");
    }
}
