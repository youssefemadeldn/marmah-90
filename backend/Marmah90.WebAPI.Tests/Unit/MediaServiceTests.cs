using System.Security.Cryptography;
using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.MediaService;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;

namespace Marmah90.WebAPI.Tests.Unit;

// The media rules: who may upload what, and what has to be true of the bytes before a row is written.
// The store is a fake here on purpose: these tests are about the decisions, and the bucket is proven
// separately against the real thing.
public class MediaServiceTests
{
    private static readonly byte[] Png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x01, 0x02];

    private sealed class FakeStore : IMediaStore
    {
        public Dictionary<string, (byte[] Bytes, string ContentType)> Objects { get; } = [];
        public List<string> Deleted { get; } = [];
        public bool SupportsDirectUpload => true;
        public string PublicUrl(string key) => $"https://pub-test.r2.dev/{key}";

        public PresignedUpload CreateUpload(string key, string contentType, TimeSpan lifetime)
            => new($"https://upload.test/{key}", key, DateTime.UtcNow.Add(lifetime));

        public Task<StoredObject?> StatAsync(string key, CancellationToken ct = default)
            => Task.FromResult(Objects.TryGetValue(key, out var o)
                ? new StoredObject(o.ContentType, o.Bytes.Length, o.Bytes.Take(16).ToArray())
                : null);

        public Task DeleteAsync(string key, CancellationToken ct = default)
        {
            Deleted.Add(key);
            Objects.Remove(key);
            return Task.CompletedTask;
        }
    }

    private sealed class Harness : IAsyncDisposable
    {
        public TestHost Host { get; } = new();
        public FakeStore Store { get; } = new();
        public MediaService Service { get; }

        public Harness()
        {
            Service = new MediaService(
                Host.Root.GetRequiredService<IUnitOfWork>(),
                Host.Root.GetRequiredService<IClubContext>(),
                Store,
                Host.Clock,
                NullLogger<MediaService>.Instance);
        }

        public static string Hash(byte[] bytes) => Convert.ToHexString(SHA256.HashData(bytes)).ToLowerInvariant();

        /// <summary>Puts an object where the client's upload would have landed.</summary>
        public string Put(string key, byte[] bytes, string contentType = "image/png")
        {
            Store.Objects[key] = (bytes, contentType);
            return key;
        }

        public async Task<T> Db<T>(Func<Marmah90DbContext, Task<T>> read)
        {
            await using var scope = Host.Root.CreateAsyncScope();
            scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
            return await read(scope.ServiceProvider.GetRequiredService<Marmah90DbContext>());
        }

        public ValueTask DisposeAsync() => Host.DisposeAsync();
    }

    [Fact]
    public async Task A_logo_ticket_names_a_key_under_the_clubs_own_prefix()
    {
        await using var h = new Harness();

        var result = await h.Service.PresignClubLogoAsync("image/png", Png.Length, Harness.Hash(Png), Guid.NewGuid());

        result.Success.Should().BeTrue();
        result.Data!.Key.Should().StartWith($"clubs/{LaunchTenant.ClubId:N}-");
        result.Data.Key.Should().EndWith(".png");
        result.Data.UploadUrl.Should().StartWith("https://upload.test/");
    }

    [Fact]
    public async Task A_picture_over_the_cap_is_refused_before_it_is_uploaded()
    {
        await using var h = new Harness();

        var result = await h.Service.PresignClubLogoAsync("image/png", MediaService.MaxLogoBytes + 1, Harness.Hash(Png), Guid.NewGuid());

        result.Success.Should().BeFalse();
        result.StatusCode.Should().Be(422);
        result.ErrorCode.Should().Be(ErrorCodes.MediaTooLarge);
    }

    [Fact]
    public async Task A_type_that_is_not_a_picture_is_refused_before_it_is_uploaded()
    {
        await using var h = new Harness();

        var result = await h.Service.PresignClubLogoAsync("application/pdf", 1000, Harness.Hash(Png), Guid.NewGuid());

        result.Success.Should().BeFalse();
        result.ErrorCode.Should().Be(ErrorCodes.MediaUnsupportedType);
    }

    [Fact]
    public async Task A_key_belonging_to_another_club_cannot_be_committed()
    {
        await using var h = new Harness();
        var someoneElse = Guid.NewGuid();
        var key = h.Put($"clubs/{someoneElse:N}-{Harness.Hash(Png)[..16]}.png", Png);

        var result = await h.Service.CommitClubLogoAsync(key, Guid.NewGuid());

        result.Success.Should().BeFalse();
        result.StatusCode.Should().Be(403);
        result.ErrorCode.Should().Be(ErrorCodes.MediaKeyNotOwned);
    }

    [Fact]
    public async Task Bytes_that_are_not_a_picture_are_refused_at_commit_and_the_object_is_removed()
    {
        await using var h = new Harness();
        var bytes = System.Text.Encoding.UTF8.GetBytes("<svg onload=alert(1)></svg>");
        // The client claimed PNG at presign; the bytes are what decides.
        var key = h.Put($"clubs/{LaunchTenant.ClubId:N}-{Harness.Hash(bytes)[..16]}.png", bytes);

        var result = await h.Service.CommitClubLogoAsync(key, Guid.NewGuid());

        result.Success.Should().BeFalse();
        result.StatusCode.Should().Be(422);
        result.ErrorCode.Should().Be(ErrorCodes.MediaUnsupportedType);
        h.Store.Deleted.Should().Contain(key);
    }

    [Fact]
    public async Task A_committed_logo_sets_the_club_url_and_is_audited()
    {
        await using var h = new Harness();
        var actor = Guid.NewGuid();
        var key = h.Put($"clubs/{LaunchTenant.ClubId:N}-{Harness.Hash(Png)[..16]}.png", Png);

        var result = await h.Service.CommitClubLogoAsync(key, actor);

        result.Success.Should().BeTrue();
        result.Data!.Url.Should().Be($"https://pub-test.r2.dev/{key}");
        (await h.Db(db => db.Clubs.SingleAsync(c => c.Id == LaunchTenant.ClubId))).LogoUrl.Should().Be(result.Data.Url);
        (await h.Db(db => db.AuditLogs.CountAsync(a => a.Action == "club.logo.changed"))).Should().Be(1);
        (await h.Db(db => db.MediaAssets.CountAsync(a => a.Key == key && a.Status == MediaStatus.Active))).Should().Be(1);
    }

    [Fact]
    public async Task A_photo_can_only_be_committed_for_the_account_that_uploaded_it()
    {
        await using var h = new Harness();
        var me = Guid.NewGuid();
        var someoneElse = Guid.NewGuid();
        var key = h.Put($"users/{someoneElse:N}-avatar-{Harness.Hash(Png)[..16]}.png", Png);

        var result = await h.Service.CommitAvatarAsync(key, me);

        result.Success.Should().BeFalse();
        result.ErrorCode.Should().Be(ErrorCodes.MediaKeyNotOwned);
    }

    [Fact]
    public async Task The_twenty_first_upload_in_an_hour_is_refused()
    {
        await using var h = new Harness();
        var actor = Guid.NewGuid();
        for (var i = 0; i < MediaService.MaxUploadsPerHour; i++)
        {
            await using var scope = h.Host.Root.CreateAsyncScope();
            scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
            var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
            db.MediaAssets.Add(new MediaAsset
            {
                Id = Guid.NewGuid(),
                OwnerType = MediaOwnerType.Club,
                OwnerId = LaunchTenant.ClubId,
                ClubId = LaunchTenant.ClubId,
                Surface = MediaSurface.ClubLogo,
                Key = $"clubs/{LaunchTenant.ClubId:N}-{i:D4}.png",
                ContentType = "image/png",
                Bytes = 100,
                CreatedByUserId = actor,
                CreatedAt = h.Host.Clock.UtcNow.AddMinutes(-5),
            });
            await db.SaveChangesAsync();
        }

        var result = await h.Service.PresignClubLogoAsync("image/png", Png.Length, Harness.Hash(Png), actor);

        result.Success.Should().BeFalse();
        result.StatusCode.Should().Be(429);
        result.ErrorCode.Should().Be(ErrorCodes.MediaRateLimited);
    }
}
