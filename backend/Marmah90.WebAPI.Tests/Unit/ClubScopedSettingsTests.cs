using FluentAssertions;
using Marmah90.Repository.Repositories;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// Two clubs, two settings rows, no shared defaults: the club argument decides which row is read.
public class ClubScopedSettingsTests
{
    [Fact]
    public async Task Each_club_resolves_its_own_settings()
    {
        await using var host = new TestHost();
        var secondClub = await SecondClub.AddAsync(host, settings =>
        {
            settings.SlotMinutes = 60;
            settings.DefaultPrice = 350m;
            settings.OpenTime = new TimeOnly(9, 0);
            settings.CloseTime = new TimeOnly(23, 0);
        });

        var (first, second) = await host.Run(async sp =>
        {
            var uow = sp.GetRequiredService<Marmah90.Repository.Interfaces.IUnitOfWork>();
            return (await uow.GetPitchSettingsAsync(host.ClubId), await uow.GetPitchSettingsAsync(secondClub));
        });

        first.SlotMinutes.Should().Be(90);
        first.DefaultPrice.Should().Be(200m);
        first.OpenTime.Should().Be(new TimeOnly(15, 0));

        second.SlotMinutes.Should().Be(60);
        second.DefaultPrice.Should().Be(350m);
        second.OpenTime.Should().Be(new TimeOnly(9, 0));
    }

    [Fact]
    public async Task A_club_with_no_settings_row_throws_instead_of_borrowing_another_clubs()
    {
        await using var host = new TestHost();
        var emptyClub = Guid.NewGuid();

        var act = () => host.Run(sp =>
            sp.GetRequiredService<Marmah90.Repository.Interfaces.IUnitOfWork>().GetPitchSettingsAsync(emptyClub));

        await act.Should().ThrowAsync<ClubSettingsNotFoundException>();
    }

    [Fact]
    public async Task A_club_scoped_reader_cannot_read_another_clubs_settings_row()
    {
        await using var host = new TestHost();
        var secondClub = await SecondClub.AddAsync(host);

        var act = () => host.Run(async sp =>
        {
            var context = sp.GetRequiredService<Marmah90.Data.Tenancy.IClubContext>();
            context.SetClub(host.ClubId);
            context.SetCrossTenant(false);
            return await sp.GetRequiredService<Marmah90.Repository.Interfaces.IUnitOfWork>()
                .GetPitchSettingsAsync(secondClub);
        });

        await act.Should().ThrowAsync<ClubSettingsNotFoundException>();
    }
}
