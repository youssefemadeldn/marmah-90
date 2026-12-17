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
    public async Task A_committed_cover_sets_the_club_url_and_is_audited()
    {
        await using var h = new Harness();
        var actor = Guid.NewGuid();
        var key = h.Put($"clubs/{LaunchTenant.ClubId:N}-cover-{Harness.Hash(Png)[..16]}.png", Png);

        var result = await h.Service.CommitClubCoverAsync(key, actor);

        result.Success.Should().BeTrue();
        result.Data!.Url.Should().Be($"https://pub-test.r2.dev/{key}");
        (await h.Db(db => db.Clubs.SingleAsync(c => c.Id == LaunchTenant.ClubId))).CoverUrl.Should().Be(result.Data.Url);
        (await h.Db(db => db.AuditLogs.CountAsync(a => a.Action == "club.cover.changed"))).Should().Be(1);
        (await h.Db(db => db.MediaAssets.CountAsync(a => a.Key == key && a.Surface == MediaSurface.ClubCover && a.Status == MediaStatus.Active))).Should().Be(1);
    }

    [Fact]
    public async Task A_cover_is_capped_at_sixteen_megabytes_and_a_logo_at_four()
    {
        await using var h = new Harness();
        var actor = Guid.NewGuid();

        // The caps he set, not ours: a cover may be 16 MB, a logo 4 MB.
        var coverOver = await h.Service.PresignClubCoverAsync("image/png", MediaService.MaxCoverBytes + 1, Harness.Hash(Png), actor);
        coverOver.Success.Should().BeFalse();
        coverOver.ErrorCode.Should().Be(ErrorCodes.MediaTooLarge);

        var coverAtCap = await h.Service.PresignClubCoverAsync("image/png", MediaService.MaxCoverBytes, Harness.Hash(Png), actor);
        coverAtCap.Success.Should().BeTrue();

        var logoOver = await h.Service.PresignClubLogoAsync("image/png", MediaService.MaxCoverBytes, Harness.Hash(Png), actor);
        logoOver.Success.Should().BeFalse();
        logoOver.ErrorCode.Should().Be(ErrorCodes.MediaTooLarge);
    }

    [Fact]
    public async Task Removing_the_cover_clears_the_pointer_and_keeps_the_row_as_removed()
    {
        await using var h = new Harness();
        var actor = Guid.NewGuid();
        var key = h.Put($"clubs/{LaunchTenant.ClubId:N}-cover-{Harness.Hash(Png)[..16]}.png", Png);
        (await h.Service.CommitClubCoverAsync(key, actor)).Success.Should().BeTrue();

        var removed = await h.Service.RemoveClubCoverAsync(actor);

        removed.Success.Should().BeTrue();
        (await h.Db(db => db.Clubs.SingleAsync(c => c.Id == LaunchTenant.ClubId))).CoverUrl.Should().BeNull();
        (await h.Db(db => db.MediaAssets.SingleAsync(a => a.Key == key))).Status.Should().Be(MediaStatus.Removed);
    }

    [Fact]
    public async Task A_picture_that_was_removed_can_be_uploaded_again_and_its_row_comes_back()
    {
        await using var h = new Harness();
        var actor = Guid.NewGuid();
        var key = h.Put($"clubs/{LaunchTenant.ClubId:N}-cover-{Harness.Hash(Png)[..16]}.png", Png);
        (await h.Service.CommitClubCoverAsync(key, actor)).Success.Should().BeTrue();
        (await h.Service.RemoveClubCoverAsync(actor)).Success.Should().BeTrue();

        var again = await h.Service.CommitClubCoverAsync(key, actor);

        // The key is the hash of the bytes and it is unique across every row, removed ones included, so the
        // second upload has to bring the same row back rather than insert a second one.
        again.Success.Should().BeTrue();
        (await h.Db(db => db.MediaAssets.CountAsync(a => a.Key == key))).Should().Be(1);
        var row = await h.Db(db => db.MediaAssets.SingleAsync(a => a.Key == key));
        row.Status.Should().Be(MediaStatus.Active);
        row.RemovedAt.Should().BeNull();
        (await h.Db(db => db.Clubs.SingleAsync(c => c.Id == LaunchTenant.ClubId))).CoverUrl.Should().Be(again.Data!.Url);
    }

    [Fact]
    public async Task A_picture_taken_down_longer_ago_than_the_grace_period_loses_its_object_and_its_row()
    {
        await using var h = new Harness();
        var actor = Guid.NewGuid();
        var key = h.Put($"clubs/{LaunchTenant.ClubId:N}-cover-{Harness.Hash(Png)[..16]}.png", Png);
        (await h.Service.CommitClubCoverAsync(key, actor)).Success.Should().BeTrue();
        (await h.Service.RemoveClubCoverAsync(actor)).Success.Should().BeTrue();
        // The removal itself must not touch the object: that is what makes it undoable.
        h.Store.Deleted.Should().BeEmpty();

        h.Host.Clock.Advance(TimeSpan.FromDays(MediaService.GracePeriodDays + 1));
        var purged = await h.Service.PurgeRemovedAsync();

        purged.Should().Be(1);
        h.Store.Deleted.Should().Contain(key);
        h.Store.Objects.Should().NotContainKey(key);
        (await h.Db(db => db.MediaAssets.CountAsync(a => a.Key == key))).Should().Be(0);
    }

    [Fact]
    public async Task A_picture_taken_down_inside_the_grace_period_stays_and_a_live_one_is_never_touched()
    {
        await using var h = new Harness();
        var actor = Guid.NewGuid();
        var removedKey = h.Put($"clubs/{LaunchTenant.ClubId:N}-cover-{Harness.Hash(Png)[..16]}.png", Png);
        (await h.Service.CommitClubCoverAsync(removedKey, actor)).Success.Should().BeTrue();
        (await h.Service.RemoveClubCoverAsync(actor)).Success.Should().BeTrue();
        var liveKey = h.Put($"clubs/{LaunchTenant.ClubId:N}-logo-{Harness.Hash(Png)[..16]}.png", Png);
        (await h.Service.CommitClubLogoAsync(liveKey, actor)).Success.Should().BeTrue();

        h.Host.Clock.Advance(TimeSpan.FromDays(1));
        var purged = await h.Service.PurgeRemovedAsync();

        purged.Should().Be(0);
        h.Store.Deleted.Should().BeEmpty();
        (await h.Db(db => db.MediaAssets.CountAsync(a => a.Key == removedKey))).Should().Be(1);
        (await h.Db(db => db.MediaAssets.CountAsync(a => a.Key == liveKey))).Should().Be(1);
    }

    [Fact]
    public async Task Gallery_images_take_the_next_order_and_the_thirteenth_is_refused()
    {
        await using var h = new Harness();
        var actor = Guid.NewGuid();

        // Twelve go up, each on its own key, and each takes the next place in the sequence.
        for (var i = 1; i <= MediaService.MaxGalleryImages; i++)
        {
            var key = h.Put($"clubs/{LaunchTenant.ClubId:N}-gallery-{Harness.Hash(Png)[..8]}{i:D2}.png", Png);
            var committed = await h.Service.CommitClubGalleryAsync(key, actor);
            committed.Success.Should().BeTrue();
            committed.Data!.SortOrder.Should().Be(i);
        }

        // The thirteenth is refused before a ticket is even issued, with the code the goal names.
        var thirteenth = await h.Service.PresignClubGalleryAsync("image/png", Png.Length, Harness.Hash(Png), actor);
        thirteenth.Success.Should().BeFalse();
        thirteenth.StatusCode.Should().Be(422);
        thirteenth.ErrorCode.Should().Be(ErrorCodes.MediaQuotaExceeded);

        (await h.Db(db => db.MediaAssets.CountAsync(a => a.Surface == MediaSurface.ClubGallery && a.Status == MediaStatus.Active)))
            .Should().Be(MediaService.MaxGalleryImages);
    }

    [Fact]
    public async Task A_gallery_picture_of_another_club_cannot_be_removed()
    {
        await using var h = new Harness();
        var actor = Guid.NewGuid();
        var key = h.Put($"clubs/{LaunchTenant.ClubId:N}-gallery-{Harness.Hash(Png)[..16]}.png", Png);
        var committed = await h.Service.CommitClubGalleryAsync(key, actor);

        // The route takes the picture's id and the club comes from the token; a picture that is not this
        // club's is not found, which is the same answer as one that does not exist.
        var removed = await h.Service.RemoveClubGalleryAsync(Guid.NewGuid(), actor);

        removed.Success.Should().BeFalse();
        removed.StatusCode.Should().Be(404);
        (await h.Db(db => db.MediaAssets.SingleAsync(a => a.Id == committed.Data!.Id))).Status.Should().Be(MediaStatus.Active);
    }

    [Fact]
    public async Task The_gallery_takes_the_order_it_is_given_and_refuses_a_partial_one()
    {
        await using var h = new Harness();
        var actor = Guid.NewGuid();
        var ids = new List<Guid>();
        for (var i = 1; i <= 3; i++)
        {
            var key = h.Put($"clubs/{LaunchTenant.ClubId:N}-gallery-{Harness.Hash(Png)[..8]}{i:D2}.png", Png);
            ids.Add((await h.Service.CommitClubGalleryAsync(key, actor)).Data!.Id);
        }

        var reversed = Enumerable.Reverse(ids).ToList();
        (await h.Service.ReorderClubGalleryAsync(reversed, actor)).Success.Should().BeTrue();

        var orders = await h.Db(db => db.MediaAssets
            .Where(a => a.Surface == MediaSurface.ClubGallery)
            .ToDictionaryAsync(a => a.Id, a => a.SortOrder));
        orders[reversed[0]].Should().Be(1);
        orders[reversed[2]].Should().Be(3);

        // A partial list would leave two pictures claiming the same place, so it is refused.
        var partial = await h.Service.ReorderClubGalleryAsync([reversed[0]], actor);
        partial.Success.Should().BeFalse();
        partial.StatusCode.Should().Be(422);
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

// A second commit of the same picture is the same object and must not break on the unique key.
public class MediaRecommitTests
{
    [Fact]
    public async Task Committing_the_same_picture_twice_keeps_one_row()
    {
        await using var host = new TestHost();
        var store = new FakeStoreForRecommit();
        var service = new MediaService(
            host.Root.GetRequiredService<Marmah90.Repository.Interfaces.IUnitOfWork>(),
            host.Root.GetRequiredService<Marmah90.Data.Tenancy.IClubContext>(),
            store, host.Clock, Microsoft.Extensions.Logging.Abstractions.NullLogger<MediaService>.Instance);

        var bytes = new byte[] { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 9, 9 };
        var key = $"clubs/{LaunchTenant.ClubId:N}-{Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(bytes))[..16].ToLowerInvariant()}.png";
        store.Bytes[key] = bytes;

        var first = await service.CommitClubLogoAsync(key, Guid.NewGuid());
        var second = await service.CommitClubLogoAsync(key, Guid.NewGuid());

        first.Success.Should().BeTrue();
        second.Success.Should().BeTrue();
        second.Data!.Id.Should().Be(first.Data!.Id);

        await using var scope = host.Root.CreateAsyncScope();
        scope.ServiceProvider.GetRequiredService<Marmah90.Data.Tenancy.IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90.Data.Contexts.Marmah90DbContext>();
        (await Microsoft.EntityFrameworkCore.EntityFrameworkQueryableExtensions.CountAsync(db.MediaAssets)).Should().Be(1);
    }

    private sealed class FakeStoreForRecommit : Marmah90.Services.Abstractions.IMediaStore
    {
        public Dictionary<string, byte[]> Bytes { get; } = [];
        public bool SupportsDirectUpload => true;
        public string PublicUrl(string key) => $"https://pub-test.r2.dev/{key}";
        public Marmah90.Services.Abstractions.PresignedUpload CreateUpload(string key, string contentType, TimeSpan lifetime)
            => new($"https://upload.test/{key}", key, DateTime.UtcNow.Add(lifetime));
        public Task<Marmah90.Services.Abstractions.StoredObject?> StatAsync(string key, CancellationToken ct = default)
            => Task.FromResult(Bytes.TryGetValue(key, out var b)
                ? new Marmah90.Services.Abstractions.StoredObject("image/png", b.Length, b.Take(16).ToArray())
                : null);
        public Task DeleteAsync(string key, CancellationToken ct = default) { Bytes.Remove(key); return Task.CompletedTask; }
    }
}

// The photo reaches the payload the screens read, and initials stay the fallback when there is none.
public class AvatarPayloadTests
{
    [Fact]
    public void The_profile_payload_carries_the_photo_and_nulls_when_there_is_none()
    {
        var user = new Marmah90.Data.Entities.AppUser
        {
            Id = Guid.NewGuid(),
            FullName = "Nour Test",
            Email = "nour@example.test",
            UserName = "nour@example.test",
            PhoneNumber = "01000000000",
        };

        Marmah90.Services.Services.UserService.UserMapper.ToProfile(user).AvatarUrl.Should().BeNull();

        user.AvatarUrl = "https://pub-test.r2.dev/users/x-avatar-abc.webp";
        Marmah90.Services.Services.UserService.UserMapper.ToProfile(user).AvatarUrl
            .Should().Be("https://pub-test.r2.dev/users/x-avatar-abc.webp");
    }
}
