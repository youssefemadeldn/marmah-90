using System.Reflection;
using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.UserService;
using Marmah90.WebAPI.Controllers;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// Self-service account deletion: the caller removes their own account and the data tied
// to it, and cannot reach anybody else's.
public class AccountDeletionTests : IAsyncLifetime
{
    private readonly TestHost _host = new();

    public Task InitializeAsync() => Task.CompletedTask;
    public async Task DisposeAsync() => await _host.DisposeAsync();

    private Task<ServiceResult> Delete(Guid userId) =>
        _host.Run(sp => sp.GetRequiredService<IUserService>().DeleteMeAsync(userId));

    private static async Task<List<Slot>> GiveTheAccountSomethingToDelete(TestHost host, AppUser user, AppUser other)
    {
        var slots = await host.GenerateTodayAsync(days: 1);
        await using var scope = host.Root.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        db.Bookings.Add(new Booking
        {
            Id = Guid.NewGuid(), SlotId = slots[0].Id, ClubId = slots[0].ClubId, UserId = user.Id, CustomerName = user.FullName,
            CustomerPhone = user.PhoneNumber!, Status = BookingStatus.Confirmed, ConfirmedAt = host.Clock.UtcNow,
            PriceAtBooking = slots[0].Price,
        });
        db.Bookings.Add(new Booking
        {
            Id = Guid.NewGuid(), SlotId = slots[1].Id, ClubId = slots[1].ClubId, UserId = other.Id, CustomerName = other.FullName,
            CustomerPhone = other.PhoneNumber!, Status = BookingStatus.Confirmed, ConfirmedAt = host.Clock.UtcNow,
            PriceAtBooking = slots[1].Price,
        });
        db.DeviceTokens.Add(new DeviceToken
        {
            Id = Guid.NewGuid(), UserId = user.Id, FcmToken = $"token-{user.Id:N}", Platform = DevicePlatform.Android,
        });
        db.UserNotifications.Add(new UserNotification
        {
            Id = Guid.NewGuid(), UserId = user.Id, AnnouncementId = Guid.NewGuid(), Title = "Test", Body = "Body",
        });
        db.RefreshTokens.Add(new RefreshToken
        {
            Id = Guid.NewGuid(), UserId = user.Id, TokenHash = $"hash-{user.Id:N}",
            ExpiresAt = host.Clock.UtcNow.AddDays(7),
        });
        db.PasswordResetTokens.Add(new PasswordResetToken
        {
            Id = Guid.NewGuid(), UserId = user.Id, TokenHash = $"reset-{user.Id:N}",
            ExpiresAt = host.Clock.UtcNow.AddHours(1),
        });
        await db.SaveChangesAsync();
        return slots;
    }

    [Fact]
    public async Task Deleting_your_own_account_removes_the_account_and_the_data_tied_to_it()
    {
        var user = await _host.AddUserAsync(name: "Player One");
        var other = await _host.AddUserAsync(name: "Player Two");
        var slots = await GiveTheAccountSomethingToDelete(_host, user, other);

        var result = await Delete(user.Id);

        result.Success.Should().BeTrue();
        result.StatusCode.Should().Be(200);

        await using var scope = _host.Root.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        (await db.Users.AnyAsync(u => u.Id == user.Id)).Should().BeFalse();
        (await db.Bookings.AnyAsync(b => b.UserId == user.Id)).Should().BeFalse();
        (await db.DeviceTokens.AnyAsync(t => t.UserId == user.Id)).Should().BeFalse();
        (await db.UserNotifications.AnyAsync(n => n.UserId == user.Id)).Should().BeFalse();
        (await db.RefreshTokens.AnyAsync(t => t.UserId == user.Id)).Should().BeFalse();
        (await db.PasswordResetTokens.AnyAsync(t => t.UserId == user.Id)).Should().BeFalse();

        // The booking is gone, so its slot is free again rather than held by a row with no
        // account behind it.
        (await db.Bookings.AnyAsync(b => b.SlotId == slots[0].Id)).Should().BeFalse();
    }

    [Fact]
    public async Task The_other_player_is_untouched()
    {
        var user = await _host.AddUserAsync(name: "Player One");
        var other = await _host.AddUserAsync(name: "Player Two");
        await GiveTheAccountSomethingToDelete(_host, user, other);

        await Delete(user.Id);

        await using var scope = _host.Root.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        (await db.Users.AnyAsync(u => u.Id == other.Id)).Should().BeTrue();
        (await db.Bookings.AnyAsync(b => b.UserId == other.Id)).Should().BeTrue();
        (await db.Users.CountAsync()).Should().Be(1);
    }

    [Fact]
    public async Task An_admin_account_cannot_delete_itself()
    {
        var admin = await _host.AddUserAsync(name: "Admin One", role: UserRole.CLUB_ADMIN);

        var result = await Delete(admin.Id);

        result.Success.Should().BeFalse();
        result.ErrorCode.Should().Be(ErrorCodes.AccountDeleteAdminRefused);
        result.StatusCode.Should().Be(403);

        await using var scope = _host.Root.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        (await db.Users.AnyAsync(u => u.Id == admin.Id)).Should().BeTrue();
    }

    [Fact]
    public async Task An_unknown_account_is_not_found()
    {
        var result = await Delete(Guid.NewGuid());

        result.Success.Should().BeFalse();
        result.ErrorCode.Should().Be(ErrorCodes.NotFound);
        result.StatusCode.Should().Be(404);
    }

    [Fact]
    public async Task Deleting_twice_is_not_found_the_second_time()
    {
        var user = await _host.AddUserAsync();

        (await Delete(user.Id)).Success.Should().BeTrue();
        (await Delete(user.Id)).ErrorCode.Should().Be(ErrorCodes.NotFound);
    }

    [Fact]
    public void The_endpoint_takes_no_target_account_so_it_cannot_delete_somebody_else()
    {
        var action = typeof(MeController).GetMethod(nameof(MeController.Delete));

        action.Should().NotBeNull();
        action!.GetParameters().Should().BeEmpty(
            "the account deleted is the one the access token belongs to; a parameter would be a way to address another account");
        action.GetCustomAttribute<HttpDeleteAttribute>().Should().NotBeNull();

        // The controller carries its own route and inherits the versioned base route, so
        // only the attributes declared on MeController itself are read here.
        var routes = typeof(MeController).GetCustomAttributes<RouteAttribute>(inherit: false).ToList();
        routes.Should().ContainSingle();
        routes[0].Template.Should().Be("api/v{version:apiVersion}/me");
        routes[0].Template.Should().NotContain("{id}");
    }

    [Fact]
    public void The_endpoint_requires_a_signed_in_caller()
    {
        typeof(MeController).GetCustomAttributes<AuthorizeAttribute>(inherit: true).Should().NotBeEmpty(
            "account deletion is the caller's own account, so the caller has to be signed in");
    }
}
