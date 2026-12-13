using FluentAssertions;
using Marmah90.Data.Tenancy;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

public class ClubContextTests
{
    [Fact]
    public void A_new_context_has_no_club_and_is_not_cross_tenant()
    {
        var context = new ClubContext();

        context.ClubId.Should().Be(Guid.Empty);
        context.IsCrossTenant.Should().BeFalse("a request path must be club-scoped unless something says otherwise");
    }

    [Fact]
    public async Task Two_scopes_do_not_share_club_state()
    {
        await using var host = new TestHost();
        var clubA = Guid.NewGuid();
        var clubB = Guid.NewGuid();

        await using var first = host.Root.CreateAsyncScope();
        await using var second = host.Root.CreateAsyncScope();

        var a = first.ServiceProvider.GetRequiredService<IClubContext>();
        var b = second.ServiceProvider.GetRequiredService<IClubContext>();

        a.SetClub(clubA);
        a.SetCrossTenant(true);
        b.SetClub(clubB);
        b.SetCrossTenant(false);

        a.ClubId.Should().Be(clubA);
        a.IsCrossTenant.Should().BeTrue();
        b.ClubId.Should().Be(clubB);
        b.IsCrossTenant.Should().BeFalse();
    }
}
