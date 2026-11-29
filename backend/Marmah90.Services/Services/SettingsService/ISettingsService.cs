using Marmah90.Services.Helper;
using Marmah90.Services.Services.SettingsService.Dtos;

namespace Marmah90.Services.Services.SettingsService;

public interface ISettingsService
{
    Task<ServiceResult<PitchInfoDto>> GetPitchInfoAsync();
    Task<ServiceResult<SettingsDetailsDto>> GetAsync();
    Task<ServiceResult<SettingsDetailsDto>> UpdateAsync(UpdateSettingsDto dto);
}
