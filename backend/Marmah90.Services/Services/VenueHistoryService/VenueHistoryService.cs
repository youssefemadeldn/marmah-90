using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Specifications.VenueHistorySpecifications;
using Marmah90.Services.Helper;
using Marmah90.Services.Resources;
using Marmah90.Services.Services.VenueHistoryService.Dtos;
using Microsoft.Extensions.Localization;

namespace Marmah90.Services.Services.VenueHistoryService;

public class VenueHistoryService(
    IUnitOfWork unitOfWork,
    IStringLocalizer<SharedResource> localizer) : IVenueHistoryService
{
    private const int MaxRangeDays = 366;

    public async Task<ServiceResult<VenueHistorySummaryDto>> GetSummaryAsync(DateOnly from, DateOnly to)
    {
        if (to < from || to.DayNumber - from.DayNumber > MaxRangeDays)
            return ServiceResult<VenueHistorySummaryDto>.Fail(
                localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        var records = await unitOfWork.Repository<VenueBookingRecord, Guid>()
            .ListAllWithSpecAsync(new VenueBookingRecordsSpecs(from, to));
        var byDate = records.ToLookup(r => r.BusinessDate);

        var days = new List<VenueHistoryDayDto>();
        for (var date = from; date <= to; date = date.AddDays(1))
        {
            var day = byDate[date].ToList();
            var booked = day.Where(r => r.Status == BookingStatus.Confirmed).ToList();
            days.Add(new VenueHistoryDayDto
            {
                Date = date,
                Booked = booked.Count,
                Cancelled = day.Count(r => r.Status == BookingStatus.Cancelled),
                Expired = day.Count(r => r.Status == BookingStatus.Expired),
                Held = day.Count(r => r.Status == BookingStatus.Held),
                Total = day.Count,
                Revenue = booked.Sum(r => r.Price),
            });
        }

        var summary = new VenueHistorySummaryDto
        {
            From = from,
            To = to,
            Booked = days.Sum(d => d.Booked),
            Cancelled = days.Sum(d => d.Cancelled),
            Expired = days.Sum(d => d.Expired),
            Held = days.Sum(d => d.Held),
            Total = days.Sum(d => d.Total),
            Revenue = days.Sum(d => d.Revenue),
            Days = days,
        };

        return ServiceResult<VenueHistorySummaryDto>.Ok(summary);
    }
}
