using System.Text;
using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Tenancy;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Services.SuperAdminService;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;

namespace Marmah90.WebAPI.Tests.Unit;

// A club logo: the bytes decide what it is, the size is capped, and the club row points at the
// file the store wrote.
public class ClubLogoUploadTests
{
    private static readonly byte[] Png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x01];

    [Fact]
    public async Task The_disk_store_writes_a_content_addressed_file_and_answers_its_path()
    {
        var root = Path.Combine(Path.GetTempPath(), "logo-test-" + Guid.NewGuid().ToString("N"));
        var config = new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?> { ["Storage:ClubLogoPath"] = root })
            .Build();
        var store = new DiskClubLogoStore(config, NullLogger<DiskClubLogoStore>.Instance);
        var clubId = Guid.NewGuid();

        await using (var content = new MemoryStream(Png))
        {
            var url = await store.SaveAsync(clubId, content, ".png");
            url.Should().StartWith("/media/clubs/").And.EndWith(".png");
            File.Exists(Path.Combine(root, Path.GetFileName(url))).Should().BeTrue();
        }

        // The same bytes again is the same file: a re-upload does not litter the volume.
        await using (var again = new MemoryStream(Png))
        {
            var url = await store.SaveAsync(clubId, again, ".png");
            Directory.GetFiles(root).Should().ContainSingle();
            url.Should().StartWith("/media/clubs/");
        }

        Directory.Delete(root, recursive: true);
    }

    [Fact]
    public async Task An_upload_sets_the_club_url_and_is_audited()
    {
        await using var host = new TestHost();
        await using var content = new MemoryStream(Png);

        var result = await host.Run(sp => sp.GetRequiredService<ISuperAdminService>()
            .SetLogoAsync(LaunchTenant.ClubId, content, "image/png", Guid.NewGuid()));

        result.Success.Should().BeTrue();
        result.Data!.LogoUrl.Should().StartWith("/media/clubs/");

        await using var scope = host.Root.CreateAsyncScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        (await db.Clubs.SingleAsync(c => c.Id == LaunchTenant.ClubId)).LogoUrl.Should().StartWith("/media/clubs/");
        (await db.AuditLogs.CountAsync(a => a.Action == "club.logo.changed")).Should().Be(1);
    }

    [Fact]
    public async Task A_file_that_is_not_an_image_is_refused_whatever_it_is_called()
    {
        await using var host = new TestHost();
        await using var content = new MemoryStream(Encoding.UTF8.GetBytes("<svg onload=alert(1)></svg>"));

        var result = await host.Run(sp => sp.GetRequiredService<ISuperAdminService>()
            .SetLogoAsync(LaunchTenant.ClubId, content, "image/png", Guid.NewGuid()));

        result.Success.Should().BeFalse();
        result.StatusCode.Should().Be(422);
    }

    [Fact]
    public async Task An_upload_over_the_cap_is_refused()
    {
        await using var host = new TestHost();
        var tooBig = new byte[SuperAdminService.MaxLogoBytes + 1];
        Png.CopyTo(tooBig, 0);
        await using var content = new MemoryStream(tooBig);

        var result = await host.Run(sp => sp.GetRequiredService<ISuperAdminService>()
            .SetLogoAsync(LaunchTenant.ClubId, content, "image/png", Guid.NewGuid()));

        result.Success.Should().BeFalse();
        result.StatusCode.Should().Be(422);
    }
}
