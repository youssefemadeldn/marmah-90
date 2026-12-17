using Marmah90.Data.Entities;
using Marmah90.Repository.Interfaces;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Resources;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.MediaService;

/// <summary>
/// The report rules in one place. A report names a picture and the person it belongs to; the picture has to
/// be a person's photo (a club's logo has no reporter), a second report by the same person is the same
/// report, and the row is what a reviewer reads.
/// </summary>
public class MediaReportService(
    IUnitOfWork unitOfWork,
    IClock clock,
    IMediaStore mediaStore,
    IStringLocalizer<SharedResource> localizer,
    ILogger<MediaReportService> logger) : IMediaReportService
{
    public const int MaxNoteLength = 500;

    public async Task<ServiceResult<MediaReportDto>> ReportAsync(Guid reporterId, ReportMediaDto dto, CancellationToken ct = default)
    {
        if (!Enum.TryParse<MediaReportReason>(dto.Reason, ignoreCase: true, out var reason))
            return ServiceResult<MediaReportDto>.Fail(localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        var note = string.IsNullOrWhiteSpace(dto.Note) ? null : dto.Note.Trim();
        if (note is { Length: > MaxNoteLength })
            return ServiceResult<MediaReportDto>.Fail(localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        var asset = await unitOfWork.Repository<MediaAsset, Guid>().GetByIdAsync(dto.MediaAssetId);
        // Only a person's photo can be reported: a club's logo is the club's, and a player has no business
        // hiding it from themselves.
        if (asset is null || asset.OwnerType != MediaOwnerType.User)
            return ServiceResult<MediaReportDto>.NotFound("That picture is not one a person can report.", ErrorCodes.NotFound);

        if (asset.OwnerId == reporterId)
            return ServiceResult<MediaReportDto>.Fail("That is your own picture.", ErrorCodes.ValidationFailed, 422);

        var repo = unitOfWork.Repository<MediaReport, Guid>();
        var existing = (await repo.ListAllAsync())
            .FirstOrDefault(r => r.MediaAssetId == asset.Id && r.ReporterUserId == reporterId);
        if (existing is not null)
            // A second tap is the same report. Answering 409 would blame the person for tapping twice.
            return ServiceResult<MediaReportDto>.Ok(ToDto(existing, asset), "Already reported");

        var report = new MediaReport
        {
            Id = Guid.NewGuid(),
            MediaAssetId = asset.Id,
            ReporterUserId = reporterId,
            ReportedUserId = asset.OwnerId,
            SlotId = dto.SlotId,
            Reason = reason,
            Note = note,
            CreatedAt = clock.UtcNow,
        };
        await repo.AddAsync(report);
        await unitOfWork.SaveChangesAsync();
        logger.LogInformation("Media {AssetId} reported by {ReporterId} for {Reason}", asset.Id, reporterId, reason);
        return ServiceResult<MediaReportDto>.Ok(ToDto(report, asset), "Reported");
    }

    public async Task<IReadOnlyCollection<Guid>> HiddenOwnerIdsAsync(Guid reporterId, CancellationToken ct = default)
    {
        var rows = await unitOfWork.Repository<MediaReport, Guid>().ListAllAsync();
        return rows.Where(r => r.ReporterUserId == reporterId).Select(r => r.ReportedUserId).Distinct().ToList();
    }

    public async Task<ServiceResult<IReadOnlyList<MediaReportDto>>> ListOpenAsync(CancellationToken ct = default)
    {
        var reports = (await unitOfWork.Repository<MediaReport, Guid>().ListAllAsync())
            .Where(r => r.ReviewedAt is null)
            .OrderBy(r => r.CreatedAt)
            .ToList();
        var assets = (await unitOfWork.Repository<MediaAsset, Guid>().ListAllAsync())
            .ToDictionary(a => a.Id);
        var list = reports
            .Select(r => ToDto(r, assets.GetValueOrDefault(r.MediaAssetId)))
            .ToList();
        return ServiceResult<IReadOnlyList<MediaReportDto>>.Ok(list);
    }

    private MediaReportDto ToDto(MediaReport r, MediaAsset? asset) => new()
    {
        Id = r.Id,
        MediaAssetId = r.MediaAssetId,
        Url = asset is null ? null : mediaStore.PublicUrl(asset.Key),
        ReporterUserId = r.ReporterUserId,
        ReportedUserId = r.ReportedUserId,
        SlotId = r.SlotId,
        Reason = r.Reason.ToString(),
        Note = r.Note,
        CreatedAt = r.CreatedAt,
        ReviewedAt = r.ReviewedAt,
        Outcome = r.Outcome,
    };
}
