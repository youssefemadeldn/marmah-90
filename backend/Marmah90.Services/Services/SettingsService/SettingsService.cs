using Marmah90.Services.Abstractions;
using System.Globalization;
using Marmah90.Data.Entities;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.SettingsService.Dtos;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.SettingsService;

// Every read and write here is the request club's own settings row: the club comes from the
// context, never from the body or the query string.
public class SettingsService(
    IUnitOfWork unitOfWork,
    IClubContext clubContext,
    IClock clock,
    ILogger<SettingsService> logger) : ISettingsService
{
    public async Task<ServiceResult<PitchInfoDto>> GetPitchInfoAsync()
    {
        var settings = await unitOfWork.GetPitchSettingsAsync(clubContext.ClubId);
        // The venue label is the club's own name; the settings row no longer carries one.
        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(clubContext.ClubId);
        var arabic = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "ar";
        return ServiceResult<PitchInfoDto>.Ok(new PitchInfoDto
        {
            Name = arabic && !string.IsNullOrWhiteSpace(club?.NameAr) ? club!.NameAr! : club?.Name ?? string.Empty,
            ContactPhone = settings.ContactPhone,
            PlayerCancelMinutes = settings.PlayerCancelMinutes,
            TodayBusinessDate = PitchClock.TodayBusinessDate(clock.UtcNow, settings),
            BookingWindowDays = settings.BookingWindowDays,
        });
    }

    public async Task<ServiceResult<SettingsDetailsDto>> GetAsync()
        => ServiceResult<SettingsDetailsDto>.Ok(ToDto(await unitOfWork.GetPitchSettingsAsync(clubContext.ClubId)));

    public async Task<ServiceResult<SettingsDetailsDto>> UpdateAsync(UpdateSettingsDto dto)
    {
        logger.LogInformation("Updating {Entity}", nameof(PitchSettings));

        var settings = await unitOfWork.GetPitchSettingsAsync(clubContext.ClubId);
        settings.OpenTime = TimeOnly.ParseExact(dto.OpenTime, "HH:mm", CultureInfo.InvariantCulture);
        settings.CloseTime = TimeOnly.ParseExact(dto.CloseTime, "HH:mm", CultureInfo.InvariantCulture);
        settings.SlotMinutes = dto.SlotMinutes;
        settings.DefaultPrice = dto.DefaultPrice;
        settings.HoldMinutes = dto.HoldMinutes;
        settings.ContactPhone = dto.ContactPhone.Trim();
        settings.ReminderMinutesBefore = dto.ReminderMinutesBefore;
        settings.PlayerCancelMinutes = dto.PlayerCancelMinutes;
        settings.BookingWindowDays = dto.BookingWindowDays;
        settings.MaxActiveHoldsPerPlayer = dto.MaxActiveHoldsPerPlayer;
        settings.MaxUpcomingBookingsPerPlayer = dto.MaxUpcomingBookingsPerPlayer;

        await unitOfWork.SaveChangesAsync();
        return ServiceResult<SettingsDetailsDto>.Ok(ToDto(settings));
    }

    private static SettingsDetailsDto ToDto(PitchSettings s) => new()
    {
        OpenTime = s.OpenTime.ToString("HH:mm", CultureInfo.InvariantCulture),
        CloseTime = s.CloseTime.ToString("HH:mm", CultureInfo.InvariantCulture),
        SlotMinutes = s.SlotMinutes,
        DefaultPrice = s.DefaultPrice,
        HoldMinutes = s.HoldMinutes,
        TimeZoneId = s.TimeZoneId,
        ContactPhone = s.ContactPhone,
        ReminderMinutesBefore = s.ReminderMinutesBefore,
        PlayerCancelMinutes = s.PlayerCancelMinutes,
        BookingWindowDays = s.BookingWindowDays,
        MaxActiveHoldsPerPlayer = s.MaxActiveHoldsPerPlayer,
        MaxUpcomingBookingsPerPlayer = s.MaxUpcomingBookingsPerPlayer,
    };
}
