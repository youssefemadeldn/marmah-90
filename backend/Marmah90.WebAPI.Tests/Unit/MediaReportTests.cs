using FluentAssertions;
using Marmah90.Data.Entities;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Resources;
using Marmah90.Services.Services.BookingService;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.Services.Services.MediaService;
using Marmah90.Services.Services.SlotService;
using Marmah90.Services.Services.SlotService.Dtos;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging.Abstractions;

namespace Marmah90.WebAPI.Tests.Unit;

// G-MEDIA-10: a player reports another player's photo, it stops being drawn for them, and the report is a
// row a reviewer can read. It is not a takedown: everybody else keeps seeing the picture.
public class MediaReportTests
{
    private sealed class FakeStore : IMediaStore
    {
        public bool SupportsDirectUpload => true;
        public string PublicUrl(string key) => $"https://pub-test.r2.dev/{key}";
        public PresignedUpload CreateUpload(string key, string contentType, TimeSpan lifetime)
            => new($"https://upload.test/{key}", key, DateTime.UtcNow.Add(lifetime));
        public Task<StoredObject?> StatAsync(string key, CancellationToken ct = default) => Task.FromResult<StoredObject?>(null);
        public Task DeleteAsync(string key, CancellationToken ct = default) => Task.CompletedTask;
    }

    private sealed class Harness : IAsyncDisposable
    {
        public TestHost Host { get; } = new();
        public MediaReportService Service { get; }

        public Harness()
        {
            Service = new MediaReportService(
                Host.Root.GetRequiredService<IUnitOfWork>(),
                Host.Clock,
                new FakeStore(),
                Host.Root.GetRequiredService<IStringLocalizer<SharedResource>>(),
                NullLogger<MediaReportService>.Instance);
        }

        public async Task<Guid> AddPhotoAsync(Guid ownerId)
        {
            var asset = new MediaAsset
            {
                Id = Guid.NewGuid(),
                OwnerType = MediaOwnerType.User,
                OwnerId = ownerId,
                Surface = MediaSurface.UserAvatar,
                Key = $"users/{ownerId:N}-avatar-{Guid.NewGuid():N}",
                ContentType = "image/png",
                Bytes = 100,
                CreatedByUserId = ownerId,
                CreatedAt = Host.Clock.UtcNow,
            };
            await using var scope = Host.Root.CreateAsyncScope();
            scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
            var repo = scope.ServiceProvider.GetRequiredService<IUnitOfWork>().Repository<MediaAsset, Guid>();
            await repo.AddAsync(asset);
            await scope.ServiceProvider.GetRequiredService<IUnitOfWork>().SaveChangesAsync();
            return asset.Id;
        }

        /// <summary>Gives an account a photo the way the app does: an asset row plus the pointer on the user.
        /// Returns the asset id, which is what a card names and what a report names.</summary>
        public async Task<Guid> GivePhotoAsync(Guid ownerId)
        {
            var assetId = await AddPhotoAsync(ownerId);
            await using var scope = Host.Root.CreateAsyncScope();
            scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
            var db = scope.ServiceProvider.GetRequiredService<Marmah90.Data.Contexts.Marmah90DbContext>();
            var key = await db.MediaAssets.Where(a => a.Id == assetId).Select(a => a.Key).SingleAsync();
            var user = await db.Users.SingleAsync(u => u.Id == ownerId);
            user.AvatarUrl = key;
            await db.SaveChangesAsync();
            return assetId;
        }

        public async Task<List<MediaReport>> ReportsAsync()
        {
            await using var scope = Host.Root.CreateAsyncScope();
            scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
            var rows = await scope.ServiceProvider.GetRequiredService<IUnitOfWork>()
                .Repository<MediaReport, Guid>().ListAllAsync();
            return rows.ToList();
        }

        public ValueTask DisposeAsync() => Host.DisposeAsync();
    }

    [Fact]
    public async Task A_report_hides_that_person_from_the_reporter_and_from_nobody_else()
    {
        await using var h = new Harness();
        var owner = Guid.NewGuid();
        var reporter = Guid.NewGuid();
        var assetId = await h.AddPhotoAsync(owner);

        var report = await h.Service.ReportAsync(reporter, new ReportMediaDto
        {
            MediaAssetId = assetId, Reason = "Inappropriate", SlotId = Guid.NewGuid(),
        });

        report.Success.Should().BeTrue();
        report.Data!.ReportedUserId.Should().Be(owner);

        var forReporter = await h.Service.HiddenOwnerIdsAsync(reporter);
        var forSomeoneElse = await h.Service.HiddenOwnerIdsAsync(Guid.NewGuid());
        forReporter.Should().Contain(owner);
        forSomeoneElse.Should().NotContain(owner, "a report hides a picture from the reporter, not from the world");

        var rows = await h.ReportsAsync();
        rows.Should().ContainSingle();
        rows[0].ReporterUserId.Should().Be(reporter);
        rows[0].ReportedUserId.Should().Be(owner);
        rows[0].MediaAssetId.Should().Be(assetId);
        rows[0].Reason.Should().Be(MediaReportReason.Inappropriate);
        rows[0].ReviewedAt.Should().BeNull("an open report is one a reviewer has not read yet");
    }

    [Fact]
    public async Task A_second_report_by_the_same_person_is_the_same_report()
    {
        await using var h = new Harness();
        var owner = Guid.NewGuid();
        var reporter = Guid.NewGuid();
        var assetId = await h.AddPhotoAsync(owner);

        var first = await h.Service.ReportAsync(reporter, new ReportMediaDto { MediaAssetId = assetId, Reason = "NotThem" });
        var second = await h.Service.ReportAsync(reporter, new ReportMediaDto { MediaAssetId = assetId, Reason = "Other" });

        first.Success.Should().BeTrue();
        second.Success.Should().BeTrue("tapping twice is not an error");
        second.Data!.Id.Should().Be(first.Data!.Id);
        (await h.ReportsAsync()).Should().ContainSingle();
    }

    [Fact]
    public async Task A_club_logo_cannot_be_reported()
    {
        await using var h = new Harness();
        var clubId = LaunchTenant.ClubId;
        Guid assetId;
        await using (var scope = h.Host.Root.CreateAsyncScope())
        {
            scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
            var uow = scope.ServiceProvider.GetRequiredService<IUnitOfWork>();
            var asset = new MediaAsset
            {
                Id = Guid.NewGuid(),
                OwnerType = MediaOwnerType.Club,
                OwnerId = clubId,
                ClubId = clubId,
                Surface = MediaSurface.ClubLogo,
                Key = $"clubs/{clubId:N}-{Guid.NewGuid():N}.png",
                ContentType = "image/png",
                Bytes = 100,
                CreatedByUserId = Guid.NewGuid(),
                CreatedAt = h.Host.Clock.UtcNow,
            };
            await uow.Repository<MediaAsset, Guid>().AddAsync(asset);
            await uow.SaveChangesAsync();
            assetId = asset.Id;
        }

        var report = await h.Service.ReportAsync(Guid.NewGuid(), new ReportMediaDto { MediaAssetId = assetId, Reason = "Other" });

        report.Success.Should().BeFalse();
        report.StatusCode.Should().Be(404);
        (await h.ReportsAsync()).Should().BeEmpty();
    }

    [Fact]
    public async Task A_reason_that_is_not_one_of_the_three_is_refused()
    {
        await using var h = new Harness();
        var assetId = await h.AddPhotoAsync(Guid.NewGuid());

        var report = await h.Service.ReportAsync(Guid.NewGuid(), new ReportMediaDto { MediaAssetId = assetId, Reason = "Because" });

        report.Success.Should().BeFalse();
        report.StatusCode.Should().Be(422);
        (await h.ReportsAsync()).Should().BeEmpty();
    }

    [Fact]
    public async Task The_board_leaves_that_picture_out_for_the_reporter_and_keeps_it_for_everyone_else()
    {
        await using var h = new Harness();
        var owner = await h.Host.AddUserAsync("Owner", nickname: "Zizo");
        var reporter = await h.Host.AddUserAsync("Reporter");
        var onlooker = await h.Host.AddUserAsync("Onlooker");
        var assetId = await h.GivePhotoAsync(owner.Id);

        var slots = await h.Host.GenerateTodayAsync();
        var slot = slots.First(s => s.StartsAt > h.Host.Clock.UtcNow);
        var held = await h.Host.Run(sp => sp.GetRequiredService<IBookingService>()
            .HoldAsync(owner.Id, new HoldBookingDto { SlotId = slot.Id }));
        held.Success.Should().BeTrue();

        Task<SlotProfileDto> Card(Guid viewer) => h.Host.Run(async sp =>
            (await sp.GetRequiredService<ISlotService>().GetSlotsAsync(slot.BusinessDate, viewer))
            .Data!.Single(s => s.Id == slot.Id));

        var before = await Card(reporter.Id);
        before.BookedByAvatarUrl.Should().NotBeNull("the card names the picture it draws");
        before.BookedByAvatarAssetId.Should().Be(assetId, "a report names the picture that was on the card");

        var report = await h.Service.ReportAsync(reporter.Id, new ReportMediaDto
        {
            MediaAssetId = assetId, Reason = "NotThem", SlotId = slot.Id,
        });
        report.Success.Should().BeTrue();

        var after = await Card(reporter.Id);
        after.BookedByAvatarUrl.Should().BeNull("the reporter asked not to see that picture");
        after.BookedByAvatarAssetId.Should().BeNull("a card drawing no picture names none");
        after.BookedByName.Should().Be("Zizo", "the card is otherwise unchanged: the person is still on it");
        after.Status.Should().Be(before.Status);

        var other = await Card(onlooker.Id);
        other.BookedByAvatarUrl.Should().Be(before.BookedByAvatarUrl, "a report is not a takedown");
        other.BookedByAvatarAssetId.Should().Be(assetId);

        var ownerOwn = await Card(owner.Id);
        ownerOwn.BookedByAvatarUrl.Should().NotBeNull("the person who uploaded it still sees it");
    }
}
