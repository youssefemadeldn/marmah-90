using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Repositories;
using Marmah90.Repository.Specifications.TokenSpecifications;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.DeviceService.Dtos;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.DeviceService;

public class DeviceService(IUnitOfWork unitOfWork, IClock clock, ILogger<DeviceService> logger) : IDeviceService
{
    public async Task<ServiceResult> RegisterAsync(Guid userId, RegisterDeviceDto dto)
    {
        logger.LogInformation("Registering device for user {UserId}", userId);

        var repo = unitOfWork.Repository<DeviceToken, Guid>();
        var platform = Enum.Parse<DevicePlatform>(dto.Platform, ignoreCase: true);
        var existing = await repo.GetByIdWithSpecAsync(new DeviceTokenWithSpecs(dto.FcmToken));

        if (existing is null)
        {
            await repo.AddAsync(new DeviceToken
            {
                Id = Guid.NewGuid(),
                UserId = userId,
                FcmToken = dto.FcmToken,
                Platform = platform,
                CreatedAt = clock.UtcNow,
                LastSeenAt = clock.UtcNow,
            });
        }
        else
        {
            // The same phone can be used by another account after a logout and login.
            existing.UserId = userId;
            existing.Platform = platform;
            existing.LastSeenAt = clock.UtcNow;
        }

        try
        {
            await unitOfWork.SaveChangesAsync();
        }
        catch (UniqueConstraintViolationException)
        {
            // Two registrations of one token raced. The other one already saved it.
            logger.LogWarning("Device token registration raced for user {UserId}", userId);
        }

        return ServiceResult.Ok();
    }

    public async Task<ServiceResult> UnregisterAsync(Guid userId, string fcmToken)
    {
        var repo = unitOfWork.Repository<DeviceToken, Guid>();
        var device = await repo.GetByIdWithSpecAsync(new DeviceTokenWithSpecs(fcmToken));
        if (device is not null && device.UserId == userId)
        {
            repo.Delete(device);
            await unitOfWork.SaveChangesAsync();
        }

        return ServiceResult.Ok();
    }
}
