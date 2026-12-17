using Marmah90.Data.Entities;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Repositories;
using Marmah90.Repository.Specifications.BookingSpecifications;
using Marmah90.Repository.Specifications.SlotSpecifications;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.MediaService;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Resources;
using Marmah90.Services.Services.SlotService.Dtos;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.SlotService;

public class SlotService(
    IUnitOfWork unitOfWork,
    IClubContext clubContext,
    IClock clock,
    ISlotEvents slotEvents,
    ILogger<SlotService> logger,
    IStringLocalizer<SharedResource> localizer,
    MediaUrlResolver mediaUrlResolver,
    IMediaReportService mediaReportService) : ISlotService
{
    private const int GenerateMarginDays = 7;
    private const int MaxGenerateRangeDays = 120;

    public async Task<ServiceResult<IReadOnlyList<SlotProfileDto>>> GetSlotsAsync(DateOnly date, Guid? viewerId = null)
    {
        var settings = await unitOfWork.GetPitchSettingsAsync(clubContext.ClubId);
        var now = clock.UtcNow;

        // A club with no active pitch has nothing bookable. That is an empty day, not an error:
        // the player app shows no slots rather than a failure.
        var pitch = await unitOfWork.GetPitchAsync(clubContext.ClubId);
        if (pitch is null) return ServiceResult<IReadOnlyList<SlotProfileDto>>.Ok([]);

        await EnsureWithinGeneratedWindowAsync(pitch.Id, settings, date, date, now);

        var slots = await unitOfWork.Repository<Slot, Guid>().ListAllWithSpecAsync(new SlotWithSpecs(date, date, pitch.Id));
        // Read once for the whole day, not once per card: the viewer's reported accounts are the same set
        // for every slot on the board.
        var hidden = viewerId is null ? null : await mediaReportService.HiddenOwnerIdsAsync(viewerId.Value);
        // The picture each card draws, named by its asset row, so the app can report the exact picture it
        // showed rather than whatever happens to be on that slot later. Read once for the board.
        var avatarAssets = await AvatarAssetIdsAsync(slots, now);
        IReadOnlyList<SlotProfileDto> result = slots
            .Select(s => SlotMapper.ToProfile(s, now, mediaUrlResolver, hidden, avatarAssets))
            .ToList();
        return ServiceResult<IReadOnlyList<SlotProfileDto>>.Ok(result);
    }

    /// <summary>The asset row behind each booked player's current photo on this board. The pointer on the
    /// account (AppUser.AvatarUrl) says which object is current; the asset row is found by that key, and a
    /// pointer that matches no active row simply has no asset id. One read for the whole day, and only for
    /// the accounts actually drawn.</summary>
    private async Task<IReadOnlyDictionary<Guid, Guid>> AvatarAssetIdsAsync(IReadOnlyList<Slot> slots, DateTime now)
    {
        var drawn = slots
            .Select(s => SlotMapper.ActiveBooking(s, now)?.User)
            .Where(u => u is not null && !string.IsNullOrWhiteSpace(u.AvatarUrl))
            .Select(u => u!)
            .DistinctBy(u => u.Id)
            .ToList();
        if (drawn.Count == 0) return new Dictionary<Guid, Guid>();

        var owners = drawn.Select(u => u.Id).ToHashSet();
        var assets = (await unitOfWork.Repository<MediaAsset, Guid>().ListAllAsync())
            .Where(a => a.OwnerType == MediaOwnerType.User
                        && a.Surface == MediaSurface.UserAvatar
                        && a.Status == MediaStatus.Active
                        && owners.Contains(a.OwnerId))
            .ToList();

        var map = new Dictionary<Guid, Guid>();
        foreach (var user in drawn)
        {
            var pointer = user.AvatarUrl!.Trim();
            var asset = assets.FirstOrDefault(a =>
                a.OwnerId == user.Id
                && (pointer == a.Key || pointer.EndsWith("/" + a.Key, StringComparison.Ordinal)));
            if (asset is not null) map[user.Id] = asset.Id;
        }
        return map;
    }

    public async Task<ServiceResult<IReadOnlyList<SlotDayDto>>> GetDaysAsync(DateOnly from, DateOnly to)
    {
        if (to < from || to.DayNumber - from.DayNumber > 60)
            return ServiceResult<IReadOnlyList<SlotDayDto>>.Fail(
                localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        var settings = await unitOfWork.GetPitchSettingsAsync(clubContext.ClubId);
        var now = clock.UtcNow;

        var pitch = await unitOfWork.GetPitchAsync(clubContext.ClubId);
        if (pitch is null)
            return ServiceResult<IReadOnlyList<SlotDayDto>>.Ok(Enumerable
                .Range(0, to.DayNumber - from.DayNumber + 1)
                .Select(i => new SlotDayDto { Date = from.AddDays(i), AvailableCount = 0 })
                .ToList());

        await EnsureWithinGeneratedWindowAsync(pitch.Id, settings, from, to, now);

        var slots = await unitOfWork.Repository<Slot, Guid>().ListAllWithSpecAsync(new SlotWithSpecs(from, to, pitch.Id));
        var byDate = slots.GroupBy(s => s.BusinessDate).ToDictionary(g => g.Key,
            g => g.Count(s => SlotMapper.StatusOf(s, now) == SlotStatus.Available));

        IReadOnlyList<SlotDayDto> days = Enumerable.Range(0, to.DayNumber - from.DayNumber + 1)
            .Select(i => from.AddDays(i))
            .Select(d => new SlotDayDto { Date = d, AvailableCount = byDate.GetValueOrDefault(d) })
            .ToList();
        return ServiceResult<IReadOnlyList<SlotDayDto>>.Ok(days);
    }

    public async Task<ServiceResult<IReadOnlyList<AdminSlotDto>>> GetScheduleAsync(DateOnly date)
    {
        var settings = await unitOfWork.GetPitchSettingsAsync(clubContext.ClubId);
        var now = clock.UtcNow;
        var pitch = await unitOfWork.GetPitchAsync(clubContext.ClubId) ?? throw new ClubPitchNotFoundException(clubContext.ClubId);
        await EnsureWithinGeneratedWindowAsync(pitch.Id, settings, date, date, now);
        return await LoadAdminRangeAsync(date, date, now);
    }

    public async Task<ServiceResult<IReadOnlyList<AdminSlotDto>>> GetRangeAsync(DateOnly from, DateOnly to)
    {
        if (to < from || to.DayNumber - from.DayNumber > MaxGenerateRangeDays)
            return ServiceResult<IReadOnlyList<AdminSlotDto>>.Fail(
                localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        return await LoadAdminRangeAsync(from, to, clock.UtcNow);
    }

    public async Task<ServiceResult<AdminSlotDto>> CreateAsync(CreateSlotDto dto)
    {
        logger.LogInformation("Creating {Entity} starting {StartsAt}", nameof(Slot), dto.StartsAt);

        var settings = await unitOfWork.GetPitchSettingsAsync(clubContext.ClubId);
        // The request does not name a pitch, so it is the club's single active pitch.
        var pitch = await unitOfWork.GetPitchAsync(clubContext.ClubId) ?? throw new ClubPitchNotFoundException(clubContext.ClubId);
        var startsAt = PitchClock.Utc(dto.StartsAt);
        var endsAt = PitchClock.Utc(dto.EndsAt);
        var repo = unitOfWork.Repository<Slot, Guid>();

        var overlapping = await repo.CountWithSpecAsync(new SlotWithSpecs(startsAt, endsAt, null, pitch.Id));
        if (overlapping > 0)
        {
            logger.LogWarning("Slot overlap on create at {StartsAt}", startsAt);
            return ServiceResult<AdminSlotDto>.Conflict(localizer[ErrorCodes.SlotOverlap], ErrorCodes.SlotOverlap);
        }

        var slot = new Slot
        {
            Id = Guid.NewGuid(),
            ClubId = pitch.ClubId,
            PitchId = pitch.Id,
            StartsAt = startsAt,
            EndsAt = endsAt,
            BusinessDate = PitchClock.BusinessDateOf(startsAt, settings),
            Price = dto.Price,
            CreatedAt = clock.UtcNow,
        };

        await repo.AddAsync(slot);
        try
        {
            await unitOfWork.SaveChangesAsync();
        }
        catch (UniqueConstraintViolationException)
        {
            return ServiceResult<AdminSlotDto>.Conflict(localizer[ErrorCodes.SlotOverlap], ErrorCodes.SlotOverlap);
        }

        await slotEvents.ChangedAsync(slot.ClubId, slot.BusinessDate);
        return ServiceResult<AdminSlotDto>.Created(SlotMapper.ToAdmin(slot, clock.UtcNow));
    }

    public async Task<ServiceResult<AdminSlotDto>> UpdateAsync(Guid id, UpdateSlotDto dto)
    {
        logger.LogInformation("Updating {Entity} {Id}", nameof(Slot), id);

        var settings = await unitOfWork.GetPitchSettingsAsync(clubContext.ClubId);
        var now = clock.UtcNow;
        var repo = unitOfWork.Repository<Slot, Guid>();
        var slot = await repo.GetByIdWithSpecAsync(new SlotWithSpecs(id));
        if (slot is null)
        {
            logger.LogWarning("{Entity} {Id} not found", nameof(Slot), id);
            return ServiceResult<AdminSlotDto>.NotFound(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound);
        }

        var hasActiveBooking = SlotMapper.ActiveBooking(slot, now) is not null;
        var timeChange = dto.StartsAt.HasValue || dto.EndsAt.HasValue;
        var closing = dto.IsClosed == true && !slot.IsClosed;

        // A slot with an active booking cannot change time or be closed. Price changes never touch a booking.
        if (hasActiveBooking && (timeChange || closing))
            return ServiceResult<AdminSlotDto>.Conflict(
                localizer[ErrorCodes.SlotHasActiveBooking], ErrorCodes.SlotHasActiveBooking);

        if (timeChange)
        {
            var newStart = dto.StartsAt.HasValue ? PitchClock.Utc(dto.StartsAt.Value) : slot.StartsAt;
            var newEnd = dto.EndsAt.HasValue ? PitchClock.Utc(dto.EndsAt.Value) : slot.EndsAt;
            if (newEnd <= newStart)
                return ServiceResult<AdminSlotDto>.Fail(
                    localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

            var overlapping = await repo.CountWithSpecAsync(new SlotWithSpecs(newStart, newEnd, slot.Id, slot.PitchId));
            if (overlapping > 0)
                return ServiceResult<AdminSlotDto>.Conflict(localizer[ErrorCodes.SlotOverlap], ErrorCodes.SlotOverlap);

            slot.StartsAt = newStart;
            slot.EndsAt = newEnd;
            slot.BusinessDate = PitchClock.BusinessDateOf(newStart, settings);
        }

        if (dto.Price.HasValue) slot.Price = dto.Price.Value;
        if (dto.IsClosed.HasValue) slot.IsClosed = dto.IsClosed.Value;

        try
        {
            await unitOfWork.SaveChangesAsync();
        }
        catch (UniqueConstraintViolationException)
        {
            return ServiceResult<AdminSlotDto>.Conflict(localizer[ErrorCodes.SlotOverlap], ErrorCodes.SlotOverlap);
        }

        await slotEvents.ChangedAsync(slot.ClubId, slot.BusinessDate);
        return ServiceResult<AdminSlotDto>.Ok(SlotMapper.ToAdmin(slot, now));
    }

    public async Task<ServiceResult> DeleteAsync(Guid id)
    {
        logger.LogInformation("Deleting {Entity} {Id}", nameof(Slot), id);

        var now = clock.UtcNow;
        var repo = unitOfWork.Repository<Slot, Guid>();
        var slot = await repo.GetByIdWithSpecAsync(new SlotWithSpecs(id));
        if (slot is null)
            return ServiceResult.NotFound(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound);

        if (SlotMapper.ActiveBooking(slot, now) is not null)
            return ServiceResult.Conflict(localizer[ErrorCodes.SlotHasActiveBooking], ErrorCodes.SlotHasActiveBooking);

        // Old cancelled/expired bookings keep history, so they block a hard delete too. Close the slot instead.
        if (slot.Bookings.Count > 0)
            return ServiceResult.Conflict(localizer[ErrorCodes.SlotHasActiveBooking], ErrorCodes.SlotHasActiveBooking);

        repo.Delete(slot);
        await unitOfWork.SaveChangesAsync();
        await slotEvents.ChangedAsync(slot.ClubId, slot.BusinessDate);
        return ServiceResult.Ok();
    }

    public async Task<ServiceResult<GenerateSlotsResultDto>> GenerateAsync(GenerateSlotsDto dto)
    {
        if (dto.ToDate < dto.FromDate || dto.ToDate.DayNumber - dto.FromDate.DayNumber > MaxGenerateRangeDays)
            return ServiceResult<GenerateSlotsResultDto>.Fail(
                localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        logger.LogInformation("Generating slots from {From} to {To}", dto.FromDate, dto.ToDate);
        var pitch = await unitOfWork.GetPitchAsync(clubContext.ClubId) ?? throw new ClubPitchNotFoundException(clubContext.ClubId);
        return ServiceResult<GenerateSlotsResultDto>.Ok(await EnsureGeneratedAsync(pitch.Id, dto.FromDate, dto.ToDate));
    }

    public async Task<ServiceResult<BulkPriceResultDto>> SetPricesAsync(BulkPriceDto dto)
    {
        if (dto.ToDate < dto.FromDate || dto.ToDate.DayNumber - dto.FromDate.DayNumber > MaxGenerateRangeDays)
            return ServiceResult<BulkPriceResultDto>.Fail(
                localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        logger.LogInformation("Bulk price {Price} from {From} to {To}", dto.Price, dto.FromDate, dto.ToDate);

        var settings = await unitOfWork.GetPitchSettingsAsync(clubContext.ClubId);
        var zone = PitchClock.Zone(settings);
        var repo = unitOfWork.Repository<Slot, Guid>();
        var slots = await repo.ListAllWithSpecAsync(new SlotWithSpecs(dto.FromDate, dto.ToDate));

        var updated = 0;
        foreach (var slot in slots)
        {
            if (dto.Weekdays is { Count: > 0 } && !dto.Weekdays.Contains(slot.BusinessDate.DayOfWeek)) continue;

            if (dto.FromTime.HasValue || dto.ToTime.HasValue)
            {
                var start = TimeOnly.FromDateTime(PitchClock.ToLocal(slot.StartsAt, zone));
                var from = OrderInSession(dto.FromTime ?? settings.OpenTime, settings);
                var to = dto.ToTime.HasValue ? OrderInSession(dto.ToTime.Value, settings) : TimeSpan.MaxValue;
                var value = OrderInSession(start, settings);
                if (value < from || value >= to) continue;
            }

            slot.Price = dto.Price;
            updated++;
        }

        await unitOfWork.SaveChangesAsync();
        return ServiceResult<BulkPriceResultDto>.Ok(new BulkPriceResultDto { Updated = updated });
    }

    public async Task<GenerateSlotsResultDto> EnsureGeneratedAsync(Guid pitchId, DateOnly from, DateOnly to)
    {
        // The pitch names its club, so generation never depends on which club the caller happens
        // to have in its context: the job loops every club and calls this once per pitch.
        var pitch = await unitOfWork.Repository<Pitch, Guid>().GetByIdAsync(pitchId)
                    ?? throw new InvalidOperationException($"Pitch {pitchId} does not exist.");
        var settings = await unitOfWork.GetPitchSettingsAsync(pitch.ClubId);
        var repo = unitOfWork.Repository<Slot, Guid>();

        var candidates = new List<(DateOnly Date, DateTime StartsAt, DateTime EndsAt)>();
        for (var date = from; date <= to; date = date.AddDays(1))
            candidates.AddRange(PitchClock.SlotTimesFor(date, settings).Select(t => (date, t.StartsAt, t.EndsAt)));

        if (candidates.Count == 0) return new GenerateSlotsResultDto { Created = 0, Skipped = 0 };

        var existing = await repo.ListAllWithSpecAsync(SlotWithSpecs.StartingBetween(
            candidates.Min(c => c.StartsAt), candidates.Max(c => c.StartsAt).AddMinutes(1), pitchId));
        var existingStarts = existing.Select(s => PitchClock.Utc(s.StartsAt)).ToHashSet();

        var toCreate = candidates.Where(c => !existingStarts.Contains(c.StartsAt))
            .Select(c => new Slot
            {
                Id = Guid.NewGuid(),
                ClubId = pitch.ClubId,
                PitchId = pitch.Id,
                BusinessDate = c.Date,
                StartsAt = c.StartsAt,
                EndsAt = c.EndsAt,
                Price = settings.DefaultPrice,
                CreatedAt = clock.UtcNow,
            }).ToList();

        if (toCreate.Count > 0)
        {
            await repo.AddRangeAsync(toCreate);
            try
            {
                await unitOfWork.SaveChangesAsync();
            }
            catch (UniqueConstraintViolationException)
            {
                // Another generator won the race for some of these start times. Nothing to repair.
                logger.LogWarning("Slot generation raced with another writer for {From} to {To}", from, to);
                return new GenerateSlotsResultDto { Created = 0, Skipped = candidates.Count };
            }
        }

        return new GenerateSlotsResultDto { Created = toCreate.Count, Skipped = candidates.Count - toCreate.Count };
    }

    // Times after midnight sort after evening times inside one session.
    private static TimeSpan OrderInSession(TimeOnly time, Marmah90.Data.Entities.PitchSettings settings)
        => PitchClock.IsOvernight(settings) && time < settings.OpenTime
            ? time.ToTimeSpan() + TimeSpan.FromHours(24)
            : time.ToTimeSpan();

    private async Task EnsureWithinGeneratedWindowAsync(
        Guid pitchId, Marmah90.Data.Entities.PitchSettings settings, DateOnly from, DateOnly to, DateTime now)
    {
        var today = PitchClock.TodayBusinessDate(now, settings);
        var horizon = today.AddDays((settings.BookingWindowDays ?? 60) + GenerateMarginDays);
        var start = from < today ? today : from;
        var end = to > horizon ? horizon : to;
        if (start <= end) await EnsureGeneratedAsync(pitchId, start, end);
    }

    private async Task<ServiceResult<IReadOnlyList<AdminSlotDto>>> LoadAdminRangeAsync(DateOnly from, DateOnly to, DateTime now)
    {
        var slots = await unitOfWork.Repository<Slot, Guid>().ListAllWithSpecAsync(new SlotWithSpecs(from, to));
        IReadOnlyList<AdminSlotDto> result = slots.Select(s => SlotMapper.ToAdmin(s, now)).ToList();
        return ServiceResult<IReadOnlyList<AdminSlotDto>>.Ok(result);
    }
}
