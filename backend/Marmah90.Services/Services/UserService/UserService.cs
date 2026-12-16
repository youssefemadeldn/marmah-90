using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Specifications.AnnouncementSpecifications;
using Marmah90.Repository.Specifications.BookingSpecifications;
using Marmah90.Repository.Specifications.Paginated;
using Marmah90.Repository.Specifications.TokenSpecifications;
using Marmah90.Repository.Specifications.UserSpecifications;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Resources;
using Marmah90.Services.Services.UserService.Dtos;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.UserService;

public class UserService(
    IUnitOfWork unitOfWork,
    IClubContext clubContext,
    IClock clock,
    ILogger<UserService> logger,
    IStringLocalizer<SharedResource> localizer,
    UserManager<AppUser> userManager,
    MediaUrlResolver mediaUrlResolver) : IUserService
{
    public async Task<ServiceResult<UserDetailsDto>> GetMeAsync(Guid userId)
    {
        var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdWithSpecAsync(new UserWithSpecs(userId));
        return user is null
            ? ServiceResult<UserDetailsDto>.NotFound(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound)
            : ServiceResult<UserDetailsDto>.Ok(UserMapper.ToDetails(user, mediaUrlResolver));
    }

    public async Task<ServiceResult<UserDetailsDto>> UpdateMeAsync(Guid userId, UpdateProfileDto dto)
    {
        logger.LogInformation("Updating profile of user {UserId}", userId);

        var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdWithSpecAsync(new UserWithSpecs(userId));
        if (user is null)
            return ServiceResult<UserDetailsDto>.NotFound(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound);

        user.FullName = dto.FullName.Trim();
        user.PhoneNumber = PhoneNormalizer.Normalize(dto.Phone);
        // Optional: null clears, a value is trimmed; empty after trim clears too.
        if (dto.Nickname is not null)
            user.Nickname = string.IsNullOrWhiteSpace(dto.Nickname) ? null : dto.Nickname.Trim();
        user.PreferredLanguage = Enum.Parse<AppLanguage>(dto.PreferredLanguage, ignoreCase: true);
        await unitOfWork.SaveChangesAsync();

        return ServiceResult<UserDetailsDto>.Ok(UserMapper.ToDetails(user, mediaUrlResolver));
    }

    public async Task<ServiceResult<PaginatedResultDto<UserProfileDto>>> ListAsync(
        string? search, PaginationSpecification paging)
    {
        var repo = unitOfWork.Repository<AppUser, Guid>();
        var spec = new UserWithSpecs(search, paging, clubContext.ClubId);
        var items = await repo.ListAllWithSpecAsync(spec);
        var total = await repo.CountWithSpecAsync(spec);

        var ids = items.Select(u => u.Id).ToList();
        var bookings = ids.Count == 0
            ? []
            : await unitOfWork.Repository<Booking, Guid>().ListAllWithSpecAsync(BookingWithSpecs.ConfirmedOfUsers(ids, clubContext.ClubId));
        var counts = bookings.GroupBy(b => b.UserId!.Value).ToDictionary(g => g.Key, g => g.Count());

        return ServiceResult<PaginatedResultDto<UserProfileDto>>.Ok(new PaginatedResultDto<UserProfileDto>
        {
            Items = items.Select(u => UserMapper.ToProfile(u, counts.GetValueOrDefault(u.Id), mediaUrlResolver)).ToList(),
            Page = paging.PageIndex,
            PageSize = paging.PageSize,
            Total = total,
        });
    }

    public async Task<ServiceResult<UserProfileDto>> BlockAsync(Guid userId, BlockUserDto dto)
    {
        logger.LogInformation("Setting block {IsBlocked} on user {UserId}", dto.IsBlocked, userId);

        // Blocking follows the same rule as the list: a club admin can only reach a player who has
        // booked with them, and anyone else resolves to nothing.
        var user = await unitOfWork.Repository<AppUser, Guid>()
            .GetByIdWithSpecAsync(UserWithSpecs.InClub(userId, clubContext.ClubId));
        if (user is null)
            return ServiceResult<UserProfileDto>.NotFound(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound);

        user.IsBlocked = dto.IsBlocked;
        if (dto.IsBlocked)
        {
            // A blocked user's refresh tokens stop working at once.
            var tokens = await unitOfWork.Repository<RefreshToken, Guid>()
                .ListAllWithSpecAsync(new RefreshTokenWithSpecs(user.Id, activeOnly: true, clock.UtcNow));
            foreach (var token in tokens) token.RevokedAt = clock.UtcNow;
        }

        await unitOfWork.SaveChangesAsync();
        return ServiceResult<UserProfileDto>.Ok(UserMapper.ToProfile(user, media: mediaUrlResolver));
    }

    /// <summary>
    /// Deletes the caller's own account and the data tied to it, in one transaction.
    /// </summary>
    /// <remarks>
    /// This is a hard delete, not a soft delete with a later purge: the person asked for
    /// their data to go, and a row that stays behind with a "deleted" flag still holds it.
    /// The order is the one the deletion runbook lists: the inbox rows, the bookings and
    /// the tokens first, then the account row itself. The account row cascades the token
    /// tables and the inbox on its own, but a booking's user foreign key is SetNull, so a
    /// booking left behind would keep the player's name and phone with no account
    /// attached. Deleting the booking frees its slot, which is what an upcoming booking
    /// needs to do anyway.
    /// </remarks>
    public async Task<ServiceResult> DeleteMeAsync(Guid userId)
    {
        logger.LogInformation("Account deletion requested by user {UserId}", userId);

        var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdWithSpecAsync(new UserWithSpecs(userId));
        if (user is null)
            return ServiceResult.NotFound(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound);

        // The admin app signs in with an account of its own, and the pitch needs an admin
        // to run it. An admin account is removed by another admin, never by itself.
        if (user.Role == UserRole.CLUB_ADMIN)
        {
            logger.LogInformation("Refused self-deletion of admin account {UserId}", userId);
            return ServiceResult.Forbidden(
                localizer[ErrorCodes.AccountDeleteAdminRefused], ErrorCodes.AccountDeleteAdminRefused);
        }

        await using var transaction = await unitOfWork.BeginTransactionAsync();
        try
        {
            var notifications = await unitOfWork.Repository<UserNotification, Guid>()
                .ListAllWithSpecAsync(new UserNotificationWithSpecs(userId));
            foreach (var notification in notifications)
                unitOfWork.Repository<UserNotification, Guid>().Delete(notification);

            var bookings = await unitOfWork.Repository<Booking, Guid>()
                .ListAllWithSpecAsync(BookingWithSpecs.AllOfUser(userId));
            foreach (var booking in bookings)
                unitOfWork.Repository<Booking, Guid>().Delete(booking);

            var refreshTokens = await unitOfWork.Repository<RefreshToken, Guid>()
                .ListAllWithSpecAsync(new RefreshTokenWithSpecs(userId, activeOnly: false, clock.UtcNow));
            foreach (var token in refreshTokens)
                unitOfWork.Repository<RefreshToken, Guid>().Delete(token);

            var resetTokens = await unitOfWork.Repository<PasswordResetToken, Guid>()
                .ListAllWithSpecAsync(new PasswordResetTokensOfUserSpecs(userId));
            foreach (var token in resetTokens)
                unitOfWork.Repository<PasswordResetToken, Guid>().Delete(token);

            var deviceTokens = await unitOfWork.Repository<DeviceToken, Guid>()
                .ListAllWithSpecAsync(new DeviceTokenWithSpecs(userId));
            foreach (var token in deviceTokens)
                unitOfWork.Repository<DeviceToken, Guid>().Delete(token);

            await unitOfWork.SaveChangesAsync();

            // The account row last, through Identity, so its own side tables go with it.
            var deleted = await userManager.DeleteAsync(user);
            if (!deleted.Succeeded)
            {
                await transaction.RollbackAsync();
                logger.LogError("Deleting the account of user {UserId} failed: {Errors}", userId,
                    string.Join("; ", deleted.Errors.Select(e => e.Description)));
                return ServiceResult.ServerError(localizer[ErrorCodes.ServerError], ErrorCodes.ServerError);
            }

            await transaction.CommitAsync();
        }
        catch
        {
            await transaction.RollbackAsync();
            throw;
        }

        logger.LogInformation("Account of user {UserId} deleted at their own request", userId);
        return ServiceResult.Ok(localizer[ErrorCodes.AccountDeleted]);
    }
}
