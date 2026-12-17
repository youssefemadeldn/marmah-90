using Marmah90.Services.Helper;

namespace Marmah90.Services.Services.MediaService;

/// <summary>
/// Reporting a picture. A report hides that person's picture from the reporter and records the report for
/// review; it is not a takedown and it changes nothing for anybody else.
/// </summary>
public interface IMediaReportService
{
    Task<ServiceResult<MediaReportDto>> ReportAsync(Guid reporterId, ReportMediaDto dto, CancellationToken ct = default);

    /// <summary>The accounts whose pictures this person has reported, so a read can leave their photo out.</summary>
    Task<IReadOnlyCollection<Guid>> HiddenOwnerIdsAsync(Guid reporterId, CancellationToken ct = default);

    /// <summary>The open reports, for the platform to read. Reading them is not deciding them.</summary>
    Task<ServiceResult<IReadOnlyList<MediaReportDto>>> ListOpenAsync(CancellationToken ct = default);
}
