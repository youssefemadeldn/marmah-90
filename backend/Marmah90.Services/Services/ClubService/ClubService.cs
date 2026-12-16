using System.Text.Json;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Services.ClubService.Dtos;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.ClubService;

public interface IClubService
{
    Task<ServiceResult<ClubProfileDto>> GetOwnAsync();
    Task<ServiceResult<ClubProfileDto>> UpdateOwnAsync(UpdateClubDto dto);

    /// <summary>Register Your Club: an anonymous application, stored as a PENDING club.</summary>
    Task<ServiceResult<ClubRequestResultDto>> SubmitRequestAsync(CreateClubRequestDto dto);
}

/// <summary>
/// The request club's own profile. The club comes from the context, which the middleware filled
/// from the token, so a club admin can only ever read and write its own row.
/// </summary>
public class ClubService(
    IUnitOfWork unitOfWork,
    IClubContext clubContext,
    IClock clock,
    ILogger<ClubService> logger,
    IStringLocalizer<ClubService> localizer,
    MediaUrlResolver mediaUrlResolver) : IClubService
{
    public async Task<ServiceResult<ClubProfileDto>> GetOwnAsync()
    {
        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(clubContext.ClubId);
        return club is null
            ? ServiceResult<ClubProfileDto>.Fail(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound, 404)
            : ServiceResult<ClubProfileDto>.Ok(await ToProfileAsync(club));
    }

    public async Task<ServiceResult<ClubProfileDto>> UpdateOwnAsync(UpdateClubDto dto)
    {
        logger.LogInformation("Club {ClubId} updating its own profile", clubContext.ClubId);

        var repo = unitOfWork.Repository<Club, Guid>();
        var club = await repo.GetByIdAsync(clubContext.ClubId);
        if (club is null)
            return ServiceResult<ClubProfileDto>.Fail(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound, 404);

        if (dto.Name is { } name)
        {
            var trimmed = name.Trim();
            if (trimmed.Length is < 2 or > 100)
                return ServiceResult<ClubProfileDto>.Fail(localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);
            club.Name = trimmed;
        }

        if (dto.NameAr is { } nameAr) club.NameAr = nameAr.Trim();
        if (dto.Description is { } description) club.Description = description.Trim();
        if (dto.AddressLine is { } address) club.AddressLine = address.Trim();
        if (dto.City is { } city) club.City = city.Trim();
        if (dto.ContactPhone is { } phone) club.ContactPhone = PhoneNormalizer.Normalize(phone);

        club.UpdatedAt = clock.UtcNow;
        repo.Update(club);
        await unitOfWork.SaveChangesAsync();

        return ServiceResult<ClubProfileDto>.Ok(await ToProfileAsync(club));
    }

    public async Task<ServiceResult<ClubRequestResultDto>> SubmitRequestAsync(CreateClubRequestDto dto)
    {
        var name = dto.ClubName.Trim();
        if (name.Length is < 2 or > 100)
            return ServiceResult<ClubRequestResultDto>.Fail(localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        var email = dto.ContactEmail.Trim();
        if (!email.Contains('@') || email.Length > 200)
            return ServiceResult<ClubRequestResultDto>.Fail(localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        var now = clock.UtcNow;
        var club = new Club
        {
            Id = Guid.NewGuid(),
            Name = name,
            AddressLine = dto.AddressLine.Trim(),
            City = dto.City.Trim(),
            ContactPhone = PhoneNormalizer.Normalize(dto.ContactPhone),
            ContactName = dto.ContactName.Trim(),
            ContactEmail = email,
            Note = dto.Note?.Trim(),
            // A pending club is a club that is not visible yet: no separate request table, and
            // nothing has to be copied when it is approved.
            Status = ClubStatus.PENDING,
            CreatedAt = now,
            UpdatedAt = now,
        };

        await unitOfWork.Repository<Club, Guid>().AddAsync(club);
        await unitOfWork.Repository<Pitch, Guid>().AddAsync(
            new Pitch { Id = Guid.NewGuid(), ClubId = club.Id, Name = "Main pitch", IsActive = true, CreatedAt = now });
        await unitOfWork.Repository<PitchSettings, Guid>().AddAsync(new PitchSettings
        {
            Id = Guid.NewGuid(),
            ClubId = club.Id,
            ContactPhone = club.ContactPhone ?? string.Empty,
            OpenTime = new TimeOnly(15, 0),
            CloseTime = new TimeOnly(2, 0),
            SlotMinutes = 90,
            TimeZoneId = "Africa/Cairo",
        });
        // An applicant has no account, so the actor is null; the club id is the row the request
        // created, which is what a super admin approves later.
        await unitOfWork.Repository<AuditLog, Guid>().AddAsync(new AuditLog
        {
            Id = Guid.NewGuid(),
            ActorUserId = null,
            ClubId = club.Id,
            Action = "club.requested",
            Payload = JsonSerializer.Serialize(new
            {
                club.Name,
                club.City,
                club.ContactName,
                club.ContactEmail,
            }),
            CreatedAt = now,
        });
        await unitOfWork.SaveChangesAsync();

        logger.LogInformation("Club request received for {ClubId}", club.Id);
        return ServiceResult<ClubRequestResultDto>.Created(new ClubRequestResultDto { ClubId = club.Id, ResponseDays = 2 });
    }

    /// <summary>The gallery rows in order, resolved at read like every other media URL.</summary>
    private async Task<IReadOnlyList<ClubGalleryImageDto>> GalleryAsync(Guid clubId)
    {
        var rows = (await unitOfWork.Repository<MediaAsset, Guid>().ListAllAsync())
            .Where(a => a.ClubId == clubId
                        && a.Surface == MediaSurface.ClubGallery
                        && a.Status == MediaStatus.Active)
            .OrderBy(a => a.SortOrder)
            .Select(a => new ClubGalleryImageDto
            {
                Id = a.Id,
                Url = mediaUrlResolver.Resolve(a.Key) ?? string.Empty,
                SortOrder = a.SortOrder,
            })
            .ToList();
        return rows;
    }

    private async Task<ClubProfileDto> ToProfileAsync(Club club) => new()
    {
        Id = club.Id,
        Name = club.Name,
        NameAr = club.NameAr,
        LogoUrl = mediaUrlResolver.Resolve(club.LogoUrl),
        CoverUrl = mediaUrlResolver.Resolve(club.CoverUrl),
        GalleryImages = await GalleryAsync(club.Id),
        Description = club.Description,
        AddressLine = club.AddressLine,
        City = club.City,
        ContactPhone = club.ContactPhone,
        Status = club.Status.ToString(),
    };
}
