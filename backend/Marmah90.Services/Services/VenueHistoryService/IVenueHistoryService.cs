using Marmah90.Services.Helper;
using Marmah90.Services.Services.VenueHistoryService.Dtos;

namespace Marmah90.Services.Services.VenueHistoryService;

public interface IVenueHistoryService
{
    /// <summary>
    /// The venue's bookings and revenue for a range of business days, read from
    /// the record that holds no personal data. Nothing here is affected by an
    /// account being deleted.
    /// </summary>
    Task<ServiceResult<VenueHistorySummaryDto>> GetSummaryAsync(DateOnly from, DateOnly to);
}
