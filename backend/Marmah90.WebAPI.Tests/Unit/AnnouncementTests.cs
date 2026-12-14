using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Services.Services.AnnouncementService;
using Marmah90.Services.Services.AnnouncementService.Dtos;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

public class AnnouncementTests : IAsyncLifetime
{
    private readonly TestHost _host = new();
    private AppUser _admin = null!;
    private AppUser _p1 = null!;
    private AppUser _p2 = null!;
    private AppUser _blocked = null!;

    public async Task InitializeAsync()
    {
        _admin = await _host.AddUserAsync("Mohsen", UserRole.CLUB_ADMIN);
        _p1 = await _host.AddUserAsync("Player One");
        _p2 = await _host.AddUserAsync("Player Two");
        _blocked = await _host.AddUserAsync("Blocked");
        var slots = await _host.GenerateTodayAsync(days: 10);
        await Db(async db =>
        {
            (await db.Users.FirstAsync(u => u.Id == _blocked.Id)).IsBlocked = true;

            // The audience is "players with a booking at this club", so the two players this file
            // treats as the club's players have booked here before. Cancelled bookings, so the
            // BookedThisWeek test still has only the one upcoming booking it creates itself.
            db.Bookings.AddRange(
                new Booking
                {
                    Id = Guid.NewGuid(), SlotId = slots[0].Id, ClubId = slots[0].ClubId, UserId = _p1.Id,
                    CustomerName = "Player One", CustomerPhone = "+201001234567",
                    Status = BookingStatus.Cancelled, CancelledBy = CancelledBy.Player,
                    PriceAtBooking = slots[0].Price,
                },
                new Booking
                {
                    Id = Guid.NewGuid(), SlotId = slots[1].Id, ClubId = slots[1].ClubId, UserId = _p2.Id,
                    CustomerName = "Player Two", CustomerPhone = "+201001234567",
                    Status = BookingStatus.Cancelled, CancelledBy = CancelledBy.Player,
                    PriceAtBooking = slots[1].Price,
                });
            db.DeviceTokens.AddRange(
                new DeviceToken { Id = Guid.NewGuid(), UserId = _p1.Id, FcmToken = "tok-p1" },
                new DeviceToken { Id = Guid.NewGuid(), UserId = _p2.Id, FcmToken = "tok-p2" },
                new DeviceToken { Id = Guid.NewGuid(), UserId = _blocked.Id, FcmToken = "tok-blocked" },
                new DeviceToken { Id = Guid.NewGuid(), UserId = _admin.Id, FcmToken = "tok-admin" });
        });
    }

    public async Task DisposeAsync() => await _host.DisposeAsync();

    private async Task Db(Func<Marmah90DbContext, Task> action)
    {
        await using var scope = _host.Root.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        await action(db);
        await db.SaveChangesAsync();
    }

    private static CreateAnnouncementDto Dto(string type = "Announcement", string audience = "AllPlayers", DateTime? at = null)
        => new() { Title = "Title", Body = "Body", Type = type, Audience = audience, ScheduledFor = at };

    private Task<Marmah90.Services.Helper.ServiceResult<AnnouncementDto>> Create(CreateAnnouncementDto dto)
        => _host.Run(sp => sp.GetRequiredService<IAnnouncementService>().CreateAsync(_admin.Id, dto));

    private Task<int> Dispatch() => _host.Run(sp => sp.GetRequiredService<IAnnouncementService>().DispatchDueAsync());

    [Fact]
    public async Task Send_to_all_players_reaches_active_players_only()
    {
        (await Create(Dto())).Success.Should().BeTrue();
        (await Dispatch()).Should().Be(1);

        _host.Push.Sent.Should().ContainSingle();
        _host.Push.Sent[0].Tokens.Should().BeEquivalentTo(["tok-p1", "tok-p2"]);

        var list = await _host.Run(sp => sp.GetRequiredService<IAnnouncementService>()
            .ListAsync(new Marmah90.Repository.Specifications.Paginated.PaginationSpecification()));
        var a = list.Data!.Items.Single();
        a.Status.Should().Be("Sent");
        a.RecipientCount.Should().Be(2);
        a.DeliveredCount.Should().Be(2);
        a.FailedCount.Should().Be(0);

        var inbox = await _host.Run(sp => sp.GetRequiredService<INotificationService>()
            .ListAsync(_p1.Id, new Marmah90.Repository.Specifications.Paginated.PaginationSpecification()));
        inbox.Data!.Items.Should().ContainSingle();
        (await _host.Run(sp => sp.GetRequiredService<INotificationService>().UnreadCountAsync(_p1.Id))).Data!.Unread.Should().Be(1);
    }

    [Fact]
    public async Task Each_player_gets_the_language_of_their_app_with_fallback()
    {
        await Db(async db => (await db.Users.FirstAsync(u => u.Id == _p2.Id)).PreferredLanguage = AppLanguage.En);

        await Create(new CreateAnnouncementDto
        {
            Title = "Pitch closed Friday", Body = "Closed for maintenance.",
            TitleAr = "الملعب مقفول الجمعة", BodyAr = "مقفول للصيانة.",
            Type = "Announcement", Audience = "AllPlayers",
        });
        await Dispatch();

        _host.Push.Sent.Select(s => s.Title).Should().BeEquivalentTo(["الملعب مقفول الجمعة", "Pitch closed Friday"]);
        var inbox1 = await _host.Run(sp => sp.GetRequiredService<INotificationService>()
            .ListAsync(_p1.Id, new Marmah90.Repository.Specifications.Paginated.PaginationSpecification()));
        inbox1.Data!.Items.Single().Title.Should().Be("الملعب مقفول الجمعة");
        var inbox2 = await _host.Run(sp => sp.GetRequiredService<INotificationService>()
            .ListAsync(_p2.Id, new Marmah90.Repository.Specifications.Paginated.PaginationSpecification()));
        inbox2.Data!.Items.Single().Title.Should().Be("Pitch closed Friday");
    }

    [Fact]
    public async Task English_only_announcement_reaches_arabic_players_as_fallback()
    {
        await Create(Dto());
        await Dispatch();
        var inbox = await _host.Run(sp => sp.GetRequiredService<INotificationService>()
            .ListAsync(_p1.Id, new Marmah90.Repository.Specifications.Paginated.PaginationSpecification()));
        inbox.Data!.Items.Single().Title.Should().Be("Title");
    }

    [Fact]
    public async Task Test_push_goes_only_to_the_callers_own_devices()
    {
        var r = await _host.Run(sp => sp.GetRequiredService<INotificationService>().SendTestAsync(_p1.Id));
        r.Data!.Devices.Should().Be(1);
        _host.Push.Sent.Should().ContainSingle();
        _host.Push.Sent[0].Tokens.Should().BeEquivalentTo(["tok-p1"]);
    }

    [Fact]
    public async Task Test_push_reports_zero_devices_when_none_registered()
    {
        var nobody = await _host.AddUserAsync("No Phone");
        var r = await _host.Run(sp => sp.GetRequiredService<INotificationService>().SendTestAsync(nobody.Id));
        r.Data!.Devices.Should().Be(0);
        _host.Push.Sent.Should().BeEmpty();
    }

    [Fact]
    public async Task Dispatch_never_sends_the_same_announcement_twice()
    {
        await Create(Dto());
        await Dispatch();
        (await Dispatch()).Should().Be(0);
        _host.Push.Sent.Should().ContainSingle();
    }

    [Fact]
    public async Task Player_who_turned_a_type_off_gets_the_inbox_row_but_no_push()
    {
        await _host.Run(sp => sp.GetRequiredService<INotificationService>().UpdateSettingsAsync(_p1.Id,
            new NotificationSettingsDto { Announcements = true, Offers = false, ScheduleChanges = true }));

        await Create(Dto(type: "Offer"));
        await Dispatch();

        _host.Push.Sent[0].Tokens.Should().BeEquivalentTo(["tok-p2"]);
        var inbox = await _host.Run(sp => sp.GetRequiredService<INotificationService>()
            .ListAsync(_p1.Id, new Marmah90.Repository.Specifications.Paginated.PaginationSpecification()));
        inbox.Data!.Items.Should().ContainSingle();
    }

    [Fact]
    public async Task Booked_this_week_audience_only_includes_players_with_an_upcoming_confirmed_booking()
    {
        await Db(async db =>
        {
            var slot = await db.Slots.OrderBy(s => s.StartsAt).FirstAsync(s => s.StartsAt > _host.Clock.UtcNow.AddHours(2));
            db.Bookings.Add(new Booking
            {
                Id = Guid.NewGuid(), SlotId = slot.Id, ClubId = slot.ClubId, UserId = _p1.Id,
                CustomerName = "P1", CustomerPhone = "+201001234567", Status = BookingStatus.Confirmed,
            });
        });

        var preview = await _host.Run(sp => sp.GetRequiredService<IAnnouncementService>()
            .PreviewAsync(new AudiencePreviewRequestDto { Audience = "BookedThisWeek" }));
        preview.Data!.Recipients.Should().Be(1);
        preview.Data.Devices.Should().Be(1);

        var all = await _host.Run(sp => sp.GetRequiredService<IAnnouncementService>()
            .PreviewAsync(new AudiencePreviewRequestDto { Audience = "AllPlayers" }));
        all.Data!.Recipients.Should().Be(2);
    }

    [Fact]
    public async Task Double_tap_is_blocked_by_the_cooldown_then_allowed()
    {
        (await Create(Dto())).Success.Should().BeTrue();
        var second = await Create(Dto());
        second.Success.Should().BeFalse();
        second.ErrorCode.Should().Be("ANNOUNCEMENT_COOLDOWN");
        second.StatusCode.Should().Be(429);

        _host.Clock.Advance(TimeSpan.FromSeconds(11));
        (await Create(Dto())).Success.Should().BeTrue();
    }

    [Fact]
    public async Task Hourly_cap_counts_announcements_not_recipients()
    {
        for (var i = 0; i < 20; i++)
        {
            (await Create(Dto())).Success.Should().BeTrue();
            _host.Clock.Advance(TimeSpan.FromSeconds(11));
        }

        var over = await Create(Dto());
        over.Success.Should().BeFalse();
        over.ErrorCode.Should().Be("ANNOUNCEMENT_RATE_LIMITED");

        _host.Clock.Advance(TimeSpan.FromHours(1));
        (await Create(Dto())).Success.Should().BeTrue();
    }

    [Fact]
    public async Task Scheduled_announcement_waits_for_its_time_and_can_be_cancelled()
    {
        var at = _host.Clock.UtcNow.AddHours(2);
        var created = await Create(Dto(at: at));
        created.Data!.Status.Should().Be("Scheduled");

        (await Dispatch()).Should().Be(0);
        _host.Clock.Advance(TimeSpan.FromHours(2).Add(TimeSpan.FromSeconds(1)));
        (await Dispatch()).Should().Be(1);

        var cancelSent = await _host.Run(sp => sp.GetRequiredService<IAnnouncementService>().CancelAsync(created.Data.Id));
        cancelSent.Success.Should().BeFalse();
        cancelSent.ErrorCode.Should().Be("ANNOUNCEMENT_NOT_CANCELLABLE");

        _host.Clock.Advance(TimeSpan.FromSeconds(11));
        var later = await Create(Dto(at: _host.Clock.UtcNow.AddHours(5)));
        var cancel = await _host.Run(sp => sp.GetRequiredService<IAnnouncementService>().CancelAsync(later.Data!.Id));
        cancel.Success.Should().BeTrue();
        _host.Clock.Advance(TimeSpan.FromHours(6));
        (await Dispatch()).Should().Be(0);
    }

    [Fact]
    public async Task Mark_read_and_read_all_update_the_unread_count()
    {
        await Create(Dto());
        await Dispatch();
        var inbox = await _host.Run(sp => sp.GetRequiredService<INotificationService>()
            .ListAsync(_p1.Id, new Marmah90.Repository.Specifications.Paginated.PaginationSpecification()));
        var id = inbox.Data!.Items.Single().Id;

        (await _host.Run(sp => sp.GetRequiredService<INotificationService>().MarkReadAsync(_p2.Id, id))).Success.Should().BeFalse();
        (await _host.Run(sp => sp.GetRequiredService<INotificationService>().MarkReadAsync(_p1.Id, id))).Success.Should().BeTrue();
        (await _host.Run(sp => sp.GetRequiredService<INotificationService>().UnreadCountAsync(_p1.Id))).Data!.Unread.Should().Be(0);
    }
}
