using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Repositories;
using Marmah90.Repository.Specifications.BookingSpecifications;
using Marmah90.Repository.Specifications.Paginated;
using Marmah90.Repository.Specifications.SlotSpecifications;
using Marmah90.Repository.Specifications.TokenSpecifications;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Resources;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.Services.Services.SlotService;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.BookingService;

public class BookingService(
    IUnitOfWork unitOfWork,
    IClubContext clubContext,
    IClock clock,
    IPushSender pushSender,
    Marmah90.Services.Services.SlotService.ISlotEvents slotEvents,
    ILogger<BookingService> logger,
    IStringLocalizer<SharedResource> localizer,
    MediaUrlResolver mediaUrlResolver) : IBookingService
{
    // ---------- Player ----------

    public async Task<ServiceResult<BookingDetailsDto>> HoldAsync(Guid userId, HoldBookingDto dto)
    {
        logger.LogInformation("Holding {Entity} slot {SlotId} for user {UserId}", nameof(Booking), dto.SlotId, userId);

        var now = clock.UtcNow;

        var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdAsync(userId);
        if (user is null)
            return Fail<BookingDetailsDto>(ErrorCodes.NotFound, 404);
        if (user.IsBlocked)
            return Fail<BookingDetailsDto>(ErrorCodes.UserBlocked, 403);

        var slot = await unitOfWork.Repository<Slot, Guid>().GetByIdWithSpecAsync(new SlotWithSpecs(dto.SlotId));
        if (slot is null)
            return Fail<BookingDetailsDto>(ErrorCodes.NotFound, 404);

        if (slot.IsClosed || slot.StartsAt <= now || SlotMapper.ActiveBooking(slot, now) is not null)
            return Fail<BookingDetailsDto>(ErrorCodes.SlotNotAvailable, 409);

        // The player has no club of their own: the slot decides which club's settings, and
        // therefore which club's limits, this hold is judged against.
        var clubId = TenantClub.Of(slot);
        var settings = await unitOfWork.GetPitchSettingsAsync(clubId);
        var bookings = unitOfWork.Repository<Booking, Guid>();

        // Limits apply to players only, each one switchable off by the admin (null = off).
        if (settings.BookingWindowDays is { } windowDays)
        {
            var today = PitchClock.TodayBusinessDate(now, settings);
            if (slot.BusinessDate > today.AddDays(windowDays))
                return Fail<BookingDetailsDto>(ErrorCodes.BookingWindowExceeded, 422);
        }

        if (settings.MaxActiveHoldsPerPlayer is { } maxHolds
            && await bookings.CountWithSpecAsync(BookingWithSpecs.ActiveHoldsOf(userId, now, clubId)) >= maxHolds)
            return Fail<BookingDetailsDto>(ErrorCodes.ActiveHoldExists, 409);

        if (settings.MaxUpcomingBookingsPerPlayer is { } maxUpcoming)
        {
            var upcoming = await bookings.CountWithSpecAsync(BookingWithSpecs.UpcomingConfirmedOf(userId, now, clubId))
                           + await bookings.CountWithSpecAsync(BookingWithSpecs.ActiveHoldsOf(userId, now, clubId));
            if (upcoming >= maxUpcoming)
                return Fail<BookingDetailsDto>(ErrorCodes.BookingLimitReached, 409);
        }

        await ExpireStaleHoldsOnSlotAsync(slot.Id, now);

        var booking = new Booking
        {
            Id = Guid.NewGuid(),
            SlotId = slot.Id,
            Slot = slot,
            ClubId = clubId,
            UserId = userId,
            CustomerName = user.FullName,
            CustomerPhone = user.PhoneNumber ?? string.Empty,
            Status = BookingStatus.Held,
            PriceAtBooking = slot.Price,
            CreatedAt = now,
            HoldExpiresAt = now.AddMinutes(settings.HoldMinutes),
        };

        await bookings.AddAsync(booking);
        try
        {
            await unitOfWork.SaveChangesAsync();
        }
        catch (UniqueConstraintViolationException)
        {
            // The database partial unique index refused a second active booking: someone else won the tap.
            logger.LogWarning("Slot {SlotId} was taken before the hold was saved", slot.Id);
            return Fail<BookingDetailsDto>(ErrorCodes.SlotNotAvailable, 409);
        }

        await slotEvents.ChangedAsync(slot.ClubId, slot.BusinessDate);
        return ServiceResult<BookingDetailsDto>.Created(await DetailsAsync(booking, settings, now));
    }

    public async Task<ServiceResult<BookingDetailsDto>> ConfirmAsync(Guid userId, Guid bookingId)
    {
        logger.LogInformation("Confirming {Entity} {Id}", nameof(Booking), bookingId);

        var now = clock.UtcNow;
        var booking = await unitOfWork.Repository<Booking, Guid>()
            .GetByIdWithSpecAsync(new BookingWithSpecs(bookingId, userId));
        if (booking is null)
            return Fail<BookingDetailsDto>(ErrorCodes.NotFound, 404);

        var settings = await unitOfWork.GetPitchSettingsAsync(TenantClub.Of(booking));

        if (booking.Status == BookingStatus.Confirmed)
            return ServiceResult<BookingDetailsDto>.Ok(await DetailsAsync(booking, settings, now));

        // The server is the clock: the app's countdown is only a display.
        if (booking.Status != BookingStatus.Held || booking.HoldExpiresAt <= now)
        {
            if (booking.Status == BookingStatus.Held)
            {
                MarkExpired(booking, now);
                await unitOfWork.SaveChangesAsync();
                await slotEvents.ChangedAsync(booking.ClubId, booking.Slot.BusinessDate);
            }

            return Fail<BookingDetailsDto>(ErrorCodes.HoldExpired, 409);
        }

        booking.Status = BookingStatus.Confirmed;
        booking.ConfirmedAt = now;
        booking.HoldExpiresAt = null;
        await unitOfWork.SaveChangesAsync();

        await slotEvents.ChangedAsync(booking.ClubId, booking.Slot.BusinessDate);
        return ServiceResult<BookingDetailsDto>.Ok(await DetailsAsync(booking, settings, now));
    }

    public async Task<ServiceResult<BookingDetailsDto>> CancelAsync(Guid userId, Guid bookingId)
    {
        logger.LogInformation("Player cancelling {Entity} {Id}", nameof(Booking), bookingId);

        var now = clock.UtcNow;
        var booking = await unitOfWork.Repository<Booking, Guid>()
            .GetByIdWithSpecAsync(new BookingWithSpecs(bookingId, userId));
        if (booking is null)
            return Fail<BookingDetailsDto>(ErrorCodes.NotFound, 404);

        var settings = await unitOfWork.GetPitchSettingsAsync(TenantClub.Of(booking));

        var activeHold = booking.Status == BookingStatus.Held && booking.HoldExpiresAt > now;
        if (booking.Status != BookingStatus.Confirmed && !activeHold)
            return Fail<BookingDetailsDto>(ErrorCodes.BookingNotCancellable, 409);

        // The slot is under way: a player cannot cancel it, whatever the cancel window says. Only the admin
        // can, by phone. Checked before the window so the app can tell the two refusals apart.
        if (now >= booking.Slot.StartsAt)
        {
            logger.LogWarning("Slot already started, player cancel refused for {Entity} {Id}", nameof(Booking), bookingId);
            return Fail<BookingDetailsDto>(ErrorCodes.CancelSlotStarted, 409);
        }

        // Counted from the hold, as the design doc says. After this the admin cancels by phone.
        if (booking.Status == BookingStatus.Confirmed
            && now > booking.CreatedAt.AddMinutes(settings.PlayerCancelMinutes))
        {
            logger.LogWarning("Cancel window closed for {Entity} {Id}", nameof(Booking), bookingId);
            return Fail<BookingDetailsDto>(ErrorCodes.CancelWindowClosed, 403);
        }

        Cancel(booking, Data.Enums.CancelledBy.Player, null, null, now);
        await unitOfWork.SaveChangesAsync();

        await slotEvents.ChangedAsync(booking.ClubId, booking.Slot.BusinessDate);
        return ServiceResult<BookingDetailsDto>.Ok(await DetailsAsync(booking, settings, now));
    }

    public async Task<ServiceResult<BookingDetailsDto>> GetAsync(Guid userId, Guid bookingId)
    {
        var now = clock.UtcNow;
        var booking = await unitOfWork.Repository<Booking, Guid>()
            .GetByIdWithSpecAsync(new BookingWithSpecs(bookingId, userId));
        if (booking is null)
            return Fail<BookingDetailsDto>(ErrorCodes.NotFound, 404);

        var settings = await unitOfWork.GetPitchSettingsAsync(TenantClub.Of(booking));
        return ServiceResult<BookingDetailsDto>.Ok(await DetailsAsync(booking, settings, now));
    }

    public async Task<ServiceResult<PaginatedResultDto<BookingProfileDto>>> GetMineAsync(
        Guid userId, bool upcoming, PaginationSpecification paging)
    {
        var now = clock.UtcNow;
        var repo = unitOfWork.Repository<Booking, Guid>();

        var spec = new BookingWithSpecs(userId, upcoming, now, paging);
        var items = await repo.ListAllWithSpecAsync(spec);
        var total = await repo.CountWithSpecAsync(spec);

        // A player's bookings span clubs, so each one is displayed with the settings of the
        // club it was made at: the cancel window is that club's, not a global one. The club itself
        // comes with it, because a player with bookings at two clubs cannot tell the cards apart
        // without its name.
        var settingsByClub = await SettingsByClubAsync(items.Select(TenantClub.Of));
        var clubsById = await ClubsByIdAsync(items.Select(TenantClub.Of));

        var page = new PaginatedResultDto<BookingProfileDto>
        {
            Items = items.Select(b => BookingMapper.ToProfile(
                b, settingsByClub[TenantClub.Of(b)], now, clubsById.GetValueOrDefault(TenantClub.Of(b)), mediaUrlResolver)).ToList(),
            Page = paging.PageIndex,
            PageSize = paging.PageSize,
            Total = total,
        };
        return ServiceResult<PaginatedResultDto<BookingProfileDto>>.Ok(page);
    }

    // ---------- Admin ----------

    public async Task<ServiceResult<PaginatedResultDto<AdminBookingProfileDto>>> ListAsync(
        DateOnly? date, string? status, string? search, PaginationSpecification paging)
    {
        var now = clock.UtcNow;
        var repo = unitOfWork.Repository<Booking, Guid>();

        var spec = new BookingWithSpecs(date, status, search, now, paging, clubContext.ClubId);
        var items = await repo.ListAllWithSpecAsync(spec);
        var total = await repo.CountWithSpecAsync(spec);

        var page = new PaginatedResultDto<AdminBookingProfileDto>
        {
            Items = items.Select(b => BookingMapper.ToAdminProfile(b, now)).ToList(),
            Page = paging.PageIndex,
            PageSize = paging.PageSize,
            Total = total,
        };
        return ServiceResult<PaginatedResultDto<AdminBookingProfileDto>>.Ok(page);
    }

    public async Task<ServiceResult<AdminBookingDetailsDto>> GetAdminAsync(Guid bookingId)
    {
        var booking = await unitOfWork.Repository<Booking, Guid>()
            .GetByIdWithSpecAsync(BookingWithSpecs.ForClub(bookingId, clubContext.ClubId));
        return booking is null
            ? Fail<AdminBookingDetailsDto>(ErrorCodes.NotFound, 404)
            : ServiceResult<AdminBookingDetailsDto>.Ok(BookingMapper.ToAdminDetails(booking, clock.UtcNow));
    }

    public async Task<ServiceResult<AdminBookingDetailsDto>> CreateAsync(CreateAdminBookingDto dto)
    {
        logger.LogInformation("Admin creating {Entity} for slot {SlotId}", nameof(Booking), dto.SlotId);

        var now = clock.UtcNow;
        var slot = await unitOfWork.Repository<Slot, Guid>().GetByIdWithSpecAsync(new SlotWithSpecs(dto.SlotId));
        if (slot is null)
            return Fail<AdminBookingDetailsDto>(ErrorCodes.NotFound, 404);

        // Limits never apply to admin-created bookings.
        if (slot.IsClosed || slot.EndsAt <= now || SlotMapper.ActiveBooking(slot, now) is not null)
            return Fail<AdminBookingDetailsDto>(ErrorCodes.SlotNotAvailable, 409);

        await ExpireStaleHoldsOnSlotAsync(slot.Id, now);

        var booking = new Booking
        {
            Id = Guid.NewGuid(),
            SlotId = slot.Id,
            Slot = slot,
            ClubId = TenantClub.Of(slot),
            CustomerName = dto.CustomerName.Trim(),
            CustomerPhone = PhoneNormalizer.Normalize(dto.CustomerPhone),
            Status = BookingStatus.Confirmed,
            PriceAtBooking = slot.Price,
            CreatedAt = now,
            ConfirmedAt = now,
            CreatedByAdmin = true,
        };

        await unitOfWork.Repository<Booking, Guid>().AddAsync(booking);
        try
        {
            await unitOfWork.SaveChangesAsync();
        }
        catch (UniqueConstraintViolationException)
        {
            return Fail<AdminBookingDetailsDto>(ErrorCodes.SlotNotAvailable, 409);
        }

        await slotEvents.ChangedAsync(booking.ClubId, booking.Slot.BusinessDate);
        return ServiceResult<AdminBookingDetailsDto>.Created(BookingMapper.ToAdminDetails(booking, now));
    }

    public async Task<ServiceResult<AdminBookingDetailsDto>> AdminCancelAsync(
        Guid adminUserId, Guid bookingId, CancelBookingDto dto)
    {
        logger.LogInformation("Admin {AdminId} cancelling {Entity} {Id}", adminUserId, nameof(Booking), bookingId);

        var now = clock.UtcNow;
        var booking = await unitOfWork.Repository<Booking, Guid>()
            .GetByIdWithSpecAsync(BookingWithSpecs.ForClub(bookingId, clubContext.ClubId));
        if (booking is null)
            return Fail<AdminBookingDetailsDto>(ErrorCodes.NotFound, 404);

        if (booking.Status is not (BookingStatus.Held or BookingStatus.Confirmed))
            return Fail<AdminBookingDetailsDto>(ErrorCodes.BookingNotCancellable, 409);

        var reason = string.IsNullOrWhiteSpace(dto.Reason) ? null : dto.Reason.Trim();
        Cancel(booking, Data.Enums.CancelledBy.Admin, adminUserId, reason, now);
        await unitOfWork.SaveChangesAsync();

        await slotEvents.ChangedAsync(booking.ClubId, booking.Slot.BusinessDate);
        await NotifyPlayerOfAdminCancelAsync(booking);
        return ServiceResult<AdminBookingDetailsDto>.Ok(BookingMapper.ToAdminDetails(booking, now));
    }

    // ---------- Helpers ----------

    private static void MarkExpired(Booking booking, DateTime now)
    {
        booking.Status = BookingStatus.Expired;
        booking.CancelledBy = Data.Enums.CancelledBy.System;
        booking.CancelledAt = now;
    }

    private static void Cancel(Booking booking, CancelledBy by, Guid? adminId, string? reason, DateTime now)
    {
        booking.Status = BookingStatus.Cancelled;
        booking.CancelledBy = by;
        booking.CancelledByUserId = adminId;
        booking.CancelReason = reason;
        booking.CancelledAt = now;
        booking.HoldExpiresAt = null;
    }

    // A stale Held row still occupies the unique index, so it is flipped to Expired before a new booking is added.
    private async Task ExpireStaleHoldsOnSlotAsync(Guid slotId, DateTime now)
    {
        var held = await unitOfWork.Repository<Booking, Guid>()
            .ListAllWithSpecAsync(BookingWithSpecs.HeldForSlot(slotId));
        foreach (var stale in held.Where(b => b.HoldExpiresAt <= now))
            MarkExpired(stale, now);
    }

    private async Task NotifyPlayerOfAdminCancelAsync(Booking booking)
    {
        if (booking.UserId is not { } userId) return;

        try
        {
            var devices = await unitOfWork.Repository<DeviceToken, Guid>()
                .ListAllWithSpecAsync(new DeviceTokenWithSpecs(userId));
            if (devices.Count == 0) return;

            var user = await unitOfWork.Repository<AppUser, Guid>().GetByIdAsync(userId);
            var arabic = user?.PreferredLanguage == AppLanguage.Ar;
            var pushResult = await pushSender.SendAsync(
                devices.Select(d => d.FcmToken).ToList(),
                arabic ? "تم إلغاء الحجز" : "Booking cancelled",
                arabic ? "تم إلغاء حجزك من الإدارة." : "Your booking was cancelled by the admin.",
                new Dictionary<string, string> { ["bookingId"] = booking.Id.ToString(), ["type"] = "cancelled" });

            await PushCleanup.DeleteInvalidAsync(unitOfWork, devices, pushResult.Invalid);
        }
        catch (Exception ex)
        {
            // A push failure never blocks the cancellation that already happened.
            logger.LogWarning(ex, "Cancel push failed for booking {BookingId}", booking.Id);
        }
    }

    private async Task<Dictionary<Guid, Club>> ClubsByIdAsync(IEnumerable<Guid> clubIds)
    {
        var clubs = new Dictionary<Guid, Club>();
        foreach (var clubId in clubIds.Distinct())
        {
            if (clubId == Guid.Empty) continue;
            if (await unitOfWork.Repository<Club, Guid>().GetByIdAsync(clubId) is { } club)
                clubs[clubId] = club;
        }
        return clubs;
    }

    private async Task<Dictionary<Guid, PitchSettings>> SettingsByClubAsync(IEnumerable<Guid> clubIds)
    {
        var settings = new Dictionary<Guid, PitchSettings>();
        foreach (var clubId in clubIds.Distinct())
            settings[clubId] = await unitOfWork.GetPitchSettingsAsync(clubId);
        return settings;
    }

    private ServiceResult<T> Fail<T>(string code, int status)
        => ServiceResult<T>.Fail(localizer[code], code, status);

    // The confirmation names the club, because a player can book at more than one.
    private async Task<BookingDetailsDto> DetailsAsync(Booking booking, PitchSettings settings, DateTime now)
    {
        var club = booking.ClubId == Guid.Empty
            ? null
            : await unitOfWork.Repository<Club, Guid>().GetByIdAsync(booking.ClubId);
        return BookingMapper.ToDetails(booking, settings, now, club, mediaUrlResolver);
    }
}
