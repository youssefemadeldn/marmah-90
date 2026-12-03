using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Specifications.BookingSpecifications;
using Marmah90.Repository.Specifications.Paginated;
using Marmah90.Repository.Specifications.TokenSpecifications;
using Marmah90.Repository.Specifications.UserSpecifications;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Resources;
using Marmah90.Services.Services.UserService.Dtos;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.UserService;

public class UserService(
    IUnitOfWork unitOfWork,
    IClock clock,
    ILogger<UserService> logger,
    IStringLocalizer<SharedResource> localizer) : IUserService
{
    public async Task<ServiceResult<UserDetailsDto>> GetMeAsync(Guid userId)
    {
        var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdWithSpecAsync(new UserWithSpecs(userId));
        return user is null
            ? ServiceResult<UserDetailsDto>.NotFound(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound)
            : ServiceResult<UserDetailsDto>.Ok(UserMapper.ToDetails(user));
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

        return ServiceResult<UserDetailsDto>.Ok(UserMapper.ToDetails(user));
    }

    public async Task<ServiceResult<PaginatedResultDto<UserProfileDto>>> ListAsync(
        string? search, PaginationSpecification paging)
    {
        var repo = unitOfWork.Repository<AppUser, Guid>();
        var spec = new UserWithSpecs(search, paging);
        var items = await repo.ListAllWithSpecAsync(spec);
        var total = await repo.CountWithSpecAsync(spec);

        var ids = items.Select(u => u.Id).ToList();
        var bookings = ids.Count == 0
            ? []
            : await unitOfWork.Repository<Booking, Guid>().ListAllWithSpecAsync(BookingWithSpecs.ConfirmedOfUsers(ids));
        var counts = bookings.GroupBy(b => b.UserId!.Value).ToDictionary(g => g.Key, g => g.Count());

        return ServiceResult<PaginatedResultDto<UserProfileDto>>.Ok(new PaginatedResultDto<UserProfileDto>
        {
            Items = items.Select(u => UserMapper.ToProfile(u, counts.GetValueOrDefault(u.Id))).ToList(),
            Page = paging.PageIndex,
            PageSize = paging.PageSize,
            Total = total,
        });
    }

    public async Task<ServiceResult<UserProfileDto>> BlockAsync(Guid userId, BlockUserDto dto)
    {
        logger.LogInformation("Setting block {IsBlocked} on user {UserId}", dto.IsBlocked, userId);

        var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdWithSpecAsync(new UserWithSpecs(userId));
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
        return ServiceResult<UserProfileDto>.Ok(UserMapper.ToProfile(user));
    }
}
