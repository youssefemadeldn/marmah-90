using Marmah90.Repository.Specifications.Paginated;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.AnnouncementService.Dtos;

namespace Marmah90.Services.Services.AnnouncementService;

public interface IAnnouncementService
{
    Task<ServiceResult<AudiencePreviewDto>> PreviewAsync(AudiencePreviewRequestDto dto);
    Task<ServiceResult<AnnouncementDto>> CreateAsync(Guid adminId, CreateAnnouncementDto dto);
    Task<ServiceResult<PaginatedResultDto<AnnouncementDto>>> ListAsync(PaginationSpecification paging);
    Task<ServiceResult<AnnouncementDto>> CancelAsync(Guid id);

    // Called by the background job. Sends every due announcement once.
    Task<int> DispatchDueAsync(CancellationToken ct = default);
}

public interface INotificationService
{
    Task<ServiceResult<PaginatedResultDto<NotificationDto>>> ListAsync(Guid userId, PaginationSpecification paging);
    Task<ServiceResult<UnreadCountDto>> UnreadCountAsync(Guid userId);
    Task<ServiceResult> MarkReadAsync(Guid userId, Guid id);
    Task<ServiceResult> MarkAllReadAsync(Guid userId);
    Task<ServiceResult<NotificationSettingsDto>> GetSettingsAsync(Guid userId);
    Task<ServiceResult<NotificationSettingsDto>> UpdateSettingsAsync(Guid userId, NotificationSettingsDto dto);

    // Sends a push to the caller's own devices, so a player can check that notifications reach the phone.
    Task<ServiceResult<PushTestResultDto>> SendTestAsync(Guid userId);
}
