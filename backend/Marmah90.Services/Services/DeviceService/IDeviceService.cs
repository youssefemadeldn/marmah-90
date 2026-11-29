using Marmah90.Services.Helper;
using Marmah90.Services.Services.DeviceService.Dtos;

namespace Marmah90.Services.Services.DeviceService;

public interface IDeviceService
{
    Task<ServiceResult> RegisterAsync(Guid userId, RegisterDeviceDto dto);
    Task<ServiceResult> UnregisterAsync(Guid userId, string fcmToken);
}
