using Marmah90.Services.Helper;
using Marmah90.Services.Services.SlotService.Dtos;

namespace Marmah90.Services.Services.SlotService;

public interface ISlotService
{
    // Player
    Task<ServiceResult<IReadOnlyList<SlotProfileDto>>> GetSlotsAsync(DateOnly date);
    Task<ServiceResult<IReadOnlyList<SlotDayDto>>> GetDaysAsync(DateOnly from, DateOnly to);

    // Admin
    Task<ServiceResult<IReadOnlyList<AdminSlotDto>>> GetScheduleAsync(DateOnly date);
    Task<ServiceResult<IReadOnlyList<AdminSlotDto>>> GetRangeAsync(DateOnly from, DateOnly to);
    Task<ServiceResult<AdminSlotDto>> CreateAsync(CreateSlotDto dto);
    Task<ServiceResult<AdminSlotDto>> UpdateAsync(Guid id, UpdateSlotDto dto);
    Task<ServiceResult> DeleteAsync(Guid id);
    Task<ServiceResult<GenerateSlotsResultDto>> GenerateAsync(GenerateSlotsDto dto);
    Task<ServiceResult<BulkPriceResultDto>> SetPricesAsync(BulkPriceDto dto);

    // Used by the daily job and by lazy generation. The pitch decides which slots already exist
    // and which settings the candidate times come from.
    Task<GenerateSlotsResultDto> EnsureGeneratedAsync(Guid pitchId, DateOnly from, DateOnly to);
}
