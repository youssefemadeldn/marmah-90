using System.Security.Cryptography;
using System.Text.Json;
using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.Repository.Interfaces;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Services.SuperAdminService.Dtos;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Services.SuperAdminService;

public interface ISuperAdminService
{
    Task<ServiceResult<IReadOnlyList<SuperAdminClubDto>>> ListClubsAsync(string? status, string? city);
    Task<ServiceResult<SuperAdminClubDto>> GetClubAsync(Guid id);
    Task<ServiceResult<SuperAdminClubDto>> CreateClubAsync(CreateClubDto dto, Guid actorId);
    Task<ServiceResult<SuperAdminClubDto>> UpdateClubAsync(Guid id, UpdateClubBySuperAdminDto dto, Guid actorId);
    Task<ServiceResult<IReadOnlyList<SuperAdminClubDto>>> ListRequestsAsync();
    Task<ServiceResult<SuperAdminClubDto>> ApproveRequestAsync(Guid id, Guid actorId);
    Task<ServiceResult<SuperAdminClubDto>> RejectRequestAsync(Guid id, RejectClubRequestDto dto, Guid actorId);
    Task<ServiceResult<ClubAdminDto>> CreateAdminAsync(CreateClubAdminDto dto, Guid actorId);
    Task<ServiceResult<IReadOnlyList<ClubAdminDto>>> ListAdminsAsync(Guid clubId);
    Task<ServiceResult<SuperAdminMetricsDto>> GetMetricsAsync();
    Task<ServiceResult<SuperAdminClubDto>> SetLogoAsync(Guid id, Stream content, string contentType, Guid actorId, CancellationToken ct = default);
    Task<ServiceResult<IReadOnlyList<SuperAdminMediaDto>>> ListMediaAsync(Guid clubId);
    Task<ServiceResult> TakeDownAsync(Guid clubId, Guid assetId, Guid actorId, CancellationToken ct = default);
}

/// <summary>
/// The platform's own surface. Everything here runs cross-tenant, because a super admin acts
/// across clubs, and every write is recorded in the audit log with the actor and the club.
/// </summary>
public class SuperAdminService(
    IUnitOfWork unitOfWork,
    UserManager<AppUser> userManager,
    IEmailSender emailSender,
    IClubLogoStore logoStore,
    IClock clock,
    ILogger<SuperAdminService> logger,
    IStringLocalizer<SuperAdminService> localizer,
    MediaUrlResolver mediaUrlResolver) : ISuperAdminService
{
    public async Task<ServiceResult<IReadOnlyList<SuperAdminClubDto>>> ListClubsAsync(string? status, string? city)
    {
        var clubs = await unitOfWork.Repository<Club, Guid>().ListAllAsync();
        var filtered = clubs
            .Where(c => string.IsNullOrWhiteSpace(status) || c.Status.ToString().Equals(status, StringComparison.OrdinalIgnoreCase))
            .Where(c => string.IsNullOrWhiteSpace(city) || string.Equals(c.City, city, StringComparison.OrdinalIgnoreCase))
            .OrderBy(c => c.Name)
            .Select(ToDto)
            .ToList();
        return ServiceResult<IReadOnlyList<SuperAdminClubDto>>.Ok(filtered);
    }

    public async Task<ServiceResult<SuperAdminClubDto>> GetClubAsync(Guid id)
    {
        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(id);
        return club is null ? NotFound() : ServiceResult<SuperAdminClubDto>.Ok(ToDto(club));
    }

    public async Task<ServiceResult<SuperAdminClubDto>> CreateClubAsync(CreateClubDto dto, Guid actorId)
    {
        var name = dto.Name.Trim();
        if (name.Length is < 2 or > 100)
            return Invalid();

        var status = ParseStatus(dto.Status) ?? ClubStatus.ACTIVE;
        if (status == ClubStatus.PENDING)
            return Invalid(); // a pending club only ever comes from Register Your Club

        var now = clock.UtcNow;
        var club = new Club
        {
            Id = Guid.NewGuid(),
            Name = name,
            NameAr = dto.NameAr?.Trim(),
            City = dto.City?.Trim(),
            AddressLine = dto.AddressLine?.Trim(),
            ContactPhone = dto.ContactPhone is { } phone ? PhoneNormalizer.Normalize(phone) : null,
            LogoUrl = dto.LogoUrl?.Trim(),
            Status = status,
            CreatedAt = now,
            UpdatedAt = now,
        };

        // A club without a pitch and a settings row cannot take a booking, so both are created
        // with it rather than left for someone to notice.
        var pitch = new Pitch { Id = Guid.NewGuid(), ClubId = club.Id, Name = "Main pitch", IsActive = true, CreatedAt = now };
        var settings = new PitchSettings
        {
            Id = Guid.NewGuid(),
            ClubId = club.Id,
            ContactPhone = club.ContactPhone ?? string.Empty,
            OpenTime = new TimeOnly(15, 0),
            CloseTime = new TimeOnly(2, 0),
            SlotMinutes = 90,
            TimeZoneId = "Africa/Cairo",
        };

        await unitOfWork.Repository<Club, Guid>().AddAsync(club);
        await unitOfWork.Repository<Pitch, Guid>().AddAsync(pitch);
        await unitOfWork.Repository<PitchSettings, Guid>().AddAsync(settings);
        await AuditAsync(actorId, club.Id, "club.create", new { club.Name, Status = status.ToString() });
        await unitOfWork.SaveChangesAsync();

        logger.LogInformation("Super admin created club {ClubId}", club.Id);
        return ServiceResult<SuperAdminClubDto>.Created(ToDto(club));
    }

    public async Task<ServiceResult<SuperAdminClubDto>> UpdateClubAsync(Guid id, UpdateClubBySuperAdminDto dto, Guid actorId)
    {
        var repo = unitOfWork.Repository<Club, Guid>();
        var club = await repo.GetByIdAsync(id);
        if (club is null) return NotFound();

        if (dto.Name is { } name)
        {
            var trimmed = name.Trim();
            if (trimmed.Length is < 2 or > 100) return Invalid();
            club.Name = trimmed;
        }
        if (dto.NameAr is { } nameAr) club.NameAr = nameAr.Trim();
        if (dto.Description is { } description) club.Description = description.Trim();
        if (dto.AddressLine is { } address) club.AddressLine = address.Trim();
        if (dto.City is { } city) club.City = city.Trim();
        if (dto.ContactPhone is { } phone) club.ContactPhone = PhoneNormalizer.Normalize(phone);
        if (dto.LogoUrl is { } logo) club.LogoUrl = logo.Trim();
        if (dto.CommissionRate is { } rate)
        {
            if (rate is < 0 or > 1) return Invalid();
            club.CommissionRate = rate;
        }
        if (dto.Status is { } status)
        {
            var parsed = ParseStatus(status);
            if (parsed is null) return Invalid();
            club.Status = parsed.Value;
        }

        club.UpdatedAt = clock.UtcNow;
        repo.Update(club);
        await AuditAsync(actorId, club.Id, "club.update", new { club.Name, Status = club.Status.ToString() });
        await unitOfWork.SaveChangesAsync();

        return ServiceResult<SuperAdminClubDto>.Ok(ToDto(club));
    }

    public async Task<ServiceResult<IReadOnlyList<SuperAdminClubDto>>> ListRequestsAsync()
    {
        var clubs = await unitOfWork.Repository<Club, Guid>().ListAllAsync();
        var pending = clubs.Where(c => c.Status == ClubStatus.PENDING).OrderBy(c => c.CreatedAt).Select(ToDto).ToList();
        return ServiceResult<IReadOnlyList<SuperAdminClubDto>>.Ok(pending);
    }

    public async Task<ServiceResult<SuperAdminClubDto>> ApproveRequestAsync(Guid id, Guid actorId)
    {
        var repo = unitOfWork.Repository<Club, Guid>();
        var club = await repo.GetByIdAsync(id);
        if (club is null) return NotFound();
        if (club.Status != ClubStatus.PENDING) return Invalid();

        club.Status = ClubStatus.ACTIVE;
        club.UpdatedAt = clock.UtcNow;
        repo.Update(club);
        await AuditAsync(actorId, club.Id, "club-request.approve", new { club.Name });
        await unitOfWork.SaveChangesAsync();

        return ServiceResult<SuperAdminClubDto>.Ok(ToDto(club));
    }

    public async Task<ServiceResult<SuperAdminClubDto>> RejectRequestAsync(Guid id, RejectClubRequestDto dto, Guid actorId)
    {
        var repo = unitOfWork.Repository<Club, Guid>();
        var club = await repo.GetByIdAsync(id);
        if (club is null) return NotFound();
        if (club.Status != ClubStatus.PENDING) return Invalid();
        if (string.IsNullOrWhiteSpace(dto.Reason)) return Invalid();

        club.Status = ClubStatus.INACTIVE;
        club.UpdatedAt = clock.UtcNow;
        repo.Update(club);
        // The note is what the applicant wrote when they registered; the reason a request was
        // refused is the platform's record of the decision, and it goes in the audit log rather
        // than over their words.
        await AuditAsync(actorId, club.Id, "club-request.reject", new { club.Name, Reason = dto.Reason.Trim() });
        await unitOfWork.SaveChangesAsync();

        return ServiceResult<SuperAdminClubDto>.Ok(ToDto(club));
    }

    public async Task<ServiceResult<ClubAdminDto>> CreateAdminAsync(CreateClubAdminDto dto, Guid actorId)
    {
        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(dto.ClubId);
        if (club is null) return ServiceResult<ClubAdminDto>.Fail(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound, 404);

        var email = dto.Email.Trim();
        if (await userManager.FindByEmailAsync(email) is not null)
            return ServiceResult<ClubAdminDto>.Fail(localizer[ErrorCodes.EmailExists], ErrorCodes.EmailExists, 409);

        var password = NewTemporaryPassword();
        var user = new AppUser
        {
            Id = Guid.NewGuid(),
            FullName = dto.FullName.Trim(),
            Email = email,
            UserName = email,
            PhoneNumber = dto.Phone is { } phone ? PhoneNormalizer.Normalize(phone) : null,
            Role = UserRole.CLUB_ADMIN,
            ClubId = club.Id,
            EmailConfirmed = true,
            CreatedAt = clock.UtcNow,
        };

        var created = await userManager.CreateAsync(user, password);
        if (!created.Succeeded)
            return ServiceResult<ClubAdminDto>.Fail(localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        await AuditAsync(actorId, club.Id, "club-admin.create", new { user.Id, Email = email });
        await unitOfWork.SaveChangesAsync();

        // The password is never returned: it only travels by email, so a super admin cannot read
        // an admin's credential out of an API response.
        await emailSender.SendTemporaryPasswordAsync(email, user.FullName, club.Name, password);

        return ServiceResult<ClubAdminDto>.Created(ToAdminDto(user));
    }

    public async Task<ServiceResult<IReadOnlyList<ClubAdminDto>>> ListAdminsAsync(Guid clubId)
    {
        var admins = await unitOfWork.Repository<AppUser, Guid>().ListAllWithSpecAsync(
            Marmah90.Repository.Specifications.UserSpecifications.UserWithSpecs.StaffOfClub(clubId));
        return ServiceResult<IReadOnlyList<ClubAdminDto>>.Ok(admins.Select(ToAdminDto).ToList());
    }

    public async Task<ServiceResult<SuperAdminMetricsDto>> GetMetricsAsync()
    {
        var now = clock.UtcNow;
        var since = now.AddDays(-30);

        var clubs = (await unitOfWork.Repository<Club, Guid>().ListAllAsync()).OrderBy(c => c.Name).ToList();
        var bookings = await unitOfWork.Repository<Booking, Guid>().ListAllAsync();
        var slots = await unitOfWork.Repository<Slot, Guid>().ListAllAsync();

        var upcoming = slots.Where(s => s.StartsAt > now).ToList();
        var recent = bookings.Where(b => b.CreatedAt >= since).ToList();

        ClubMetricsDto For(Club club)
        {
            var mine = bookings.Where(b => b.ClubId == club.Id).ToList();
            return new ClubMetricsDto
            {
                ClubId = club.Id,
                ClubName = club.Name,
                Status = club.Status.ToString(),
                BookingsConfirmed = mine.Count(b => b.Status == BookingStatus.Confirmed),
                BookingsCancelled = mine.Count(b => b.Status == BookingStatus.Cancelled),
                BookingsInLast30Days = recent.Count(b => b.ClubId == club.Id),
                PlayersWhoBooked = mine.Where(b => b.UserId != null).Select(b => b.UserId!.Value).Distinct().Count(),
                SlotsAhead = upcoming.Count(s => s.ClubId == club.Id),
                LastBookingAt = mine.Count == 0 ? null : mine.Max(b => b.CreatedAt),
            };
        }

        var totals = new PlatformTotalsDto
        {
            ClubsActive = clubs.Count(c => c.Status == ClubStatus.ACTIVE),
            ClubsPending = clubs.Count(c => c.Status == ClubStatus.PENDING),
            ClubsInactive = clubs.Count(c => c.Status == ClubStatus.INACTIVE),
            BookingsConfirmed = bookings.Count(b => b.Status == BookingStatus.Confirmed),
            BookingsCancelled = bookings.Count(b => b.Status == BookingStatus.Cancelled),
            BookingsInLast30Days = recent.Count,
            PlayersWhoBooked = bookings.Where(b => b.UserId != null).Select(b => b.UserId!.Value).Distinct().Count(),
            SlotsAhead = upcoming.Count,
        };

        return ServiceResult<SuperAdminMetricsDto>.Ok(new SuperAdminMetricsDto
        {
            Totals = totals,
            Clubs = clubs.Select(For).ToList(),
        });
    }

    /// <summary>The extensions a logo may have, decided by the bytes and never by the file name.</summary>
    private static readonly (string Extension, string ContentType, byte[] Magic)[] LogoSignatures =
    [
        (".png", "image/png", [0x89, 0x50, 0x4E, 0x47]),
        (".jpg", "image/jpeg", [0xFF, 0xD8, 0xFF]),
        (".webp", "image/webp", "RIFF"u8.ToArray()),
    ];

    public const int MaxLogoBytes = 2 * 1024 * 1024;

    /// <summary>The club's pictures with their state, for the portal's pictures section.</summary>
    public async Task<ServiceResult<IReadOnlyList<SuperAdminMediaDto>>> ListMediaAsync(Guid clubId)
    {
        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(clubId);
        if (club is null) return ServiceResult<IReadOnlyList<SuperAdminMediaDto>>.NotFound("Club not found.", ErrorCodes.NotFound);

        // "In use" is answered by the pointer the apps draw from, never by Status = Active. A picture that
        // was replaced keeps its row and stays Active, because the row is the record of what a picture
        // replaced (MediaAsset says so), so three Active logos on one club all look equally present to a
        // reader that filters on status. The comparison is on the key, at the end of the URL, because the
        // stored pointer was written under whatever public base was configured when it was committed.
        var logoUrl = club.LogoUrl;
        var coverUrl = club.CoverUrl;
        bool InUse(MediaAsset a) => a.Status == MediaStatus.Active && a.Surface switch
        {
            MediaSurface.ClubLogo => logoUrl is not null && logoUrl.EndsWith(a.Key, StringComparison.Ordinal),
            MediaSurface.ClubCover => coverUrl is not null && coverUrl.EndsWith(a.Key, StringComparison.Ordinal),
            MediaSurface.ClubGallery => true,
            _ => false,
        };

        var rows = (await unitOfWork.Repository<MediaAsset, Guid>().ListAllAsync())
            .Where(a => a.ClubId == clubId)
            .OrderBy(a => a.Surface)
            .ThenBy(a => a.SortOrder)
            .Select(a => new SuperAdminMediaDto
            {
                Id = a.Id,
                Surface = a.Surface.ToString(),
                Status = a.Status.ToString(),
                InUse = InUse(a),
                Url = mediaUrlResolver.Resolve(a.Key),
                Bytes = a.Bytes,
                SortOrder = a.SortOrder,
                RemovedAt = a.RemovedAt,
            })
            .ToList();
        return ServiceResult<IReadOnlyList<SuperAdminMediaDto>>.Ok(rows);
    }

    /// <summary>
    /// Takes one picture down. The object stays in the bucket for the grace period, the row is marked
    /// Removed with who did it and when, and the pointer the apps draw from is cleared, which is what makes
    /// the picture stop rendering on the next fetch. It takes the picture's own id, never a surface name,
    /// because a gallery has many pictures of the same surface.
    /// </summary>
    public async Task<ServiceResult> TakeDownAsync(Guid clubId, Guid assetId, Guid actorId, CancellationToken ct = default)
    {
        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(clubId);
        if (club is null) return ServiceResult.NotFound("Club not found.", ErrorCodes.NotFound);

        var asset = await unitOfWork.Repository<MediaAsset, Guid>().GetByIdAsync(assetId);
        if (asset is null || asset.ClubId != clubId)
            return ServiceResult.NotFound("That picture is not this club's.", ErrorCodes.NotFound);

        if (asset.Status == MediaStatus.Removed)
            return ServiceResult.Fail("That picture is already down.", ErrorCodes.ValidationFailed, 409);

        asset.Status = MediaStatus.Removed;
        asset.RemovedAt = clock.UtcNow;
        asset.RemovedByUserId = actorId;

        // The pointer is what the apps draw from, so clearing it is the takedown. The gallery has no
        // pointer: its list is built from the active rows, so marking the row is enough.
        if (asset.Surface == MediaSurface.ClubCover) club.CoverUrl = null;
        if (asset.Surface == MediaSurface.ClubLogo) club.LogoUrl = null;
        club.UpdatedAt = clock.UtcNow;

        await unitOfWork.SaveChangesAsync();
        await AuditAsync(actorId, clubId, "club.media.takedown", new { asset.Key, Surface = asset.Surface.ToString() });
        await unitOfWork.SaveChangesAsync();
        return ServiceResult.Ok("Picture taken down");
    }

    public async Task<ServiceResult<SuperAdminClubDto>> SetLogoAsync(
        Guid id, Stream content, string contentType, Guid actorId, CancellationToken ct = default)
    {
        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(id);
        if (club is null) return NotFound();

        using var buffer = new MemoryStream();
        await content.CopyToAsync(buffer, ct);
        var bytes = buffer.ToArray();
        if (bytes.Length == 0)
            return ServiceResult<SuperAdminClubDto>.Fail(localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);
        if (bytes.Length > MaxLogoBytes)
            return ServiceResult<SuperAdminClubDto>.Fail(localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        // The file name and the browser's content type are claims; the first bytes are not.
        var signature = LogoSignatures.FirstOrDefault(s => bytes.AsSpan().StartsWith(s.Magic));
        if (signature.ContentType is null)
            return ServiceResult<SuperAdminClubDto>.Fail(localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

        using var stream = new MemoryStream(bytes);
        var url = await logoStore.SaveAsync(club.Id, stream, signature.Extension, ct);

        club.LogoUrl = url;
        club.UpdatedAt = clock.UtcNow;
        await unitOfWork.SaveChangesAsync();
        await AuditAsync(actorId, club.Id, "club.logo.changed", new { Url = url });
        await unitOfWork.SaveChangesAsync();

        logger.LogInformation("Club {ClubId} logo set by {ActorId}", club.Id, actorId);
        return ServiceResult<SuperAdminClubDto>.Ok(ToDto(club));
    }

    private async Task AuditAsync(Guid actorId, Guid? clubId, string action, object payload)
        => await unitOfWork.Repository<AuditLog, Guid>().AddAsync(new AuditLog
        {
            Id = Guid.NewGuid(),
            ActorUserId = actorId,
            ClubId = clubId,
            Action = action,
            Payload = JsonSerializer.Serialize(payload),
            CreatedAt = clock.UtcNow,
        });

    // Meets the Identity policy in this project (8 characters, no character-class rules) and is
    // meant to be changed at first sign-in.
    private static string NewTemporaryPassword()
    {
        const string alphabet = "abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789";
        var bytes = RandomNumberGenerator.GetBytes(12);
        return new string(bytes.Select(b => alphabet[b % alphabet.Length]).ToArray());
    }

    private static ClubStatus? ParseStatus(string? status)
        => Enum.TryParse<ClubStatus>(status, ignoreCase: true, out var parsed) ? parsed : null;

    private ServiceResult<SuperAdminClubDto> NotFound()
        => ServiceResult<SuperAdminClubDto>.Fail(localizer[ErrorCodes.NotFound], ErrorCodes.NotFound, 404);

    private ServiceResult<SuperAdminClubDto> Invalid()
        => ServiceResult<SuperAdminClubDto>.Fail(localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422);

    private static ClubAdminDto ToAdminDto(AppUser user) => new()
    {
        Id = user.Id,
        ClubId = user.ClubId!.Value,
        FullName = user.FullName,
        Email = user.Email ?? string.Empty,
        Phone = user.PhoneNumber,
        IsBlocked = user.IsBlocked,
    };

    private SuperAdminClubDto ToDto(Club club) => new()
    {
        Id = club.Id,
        Name = club.Name,
        NameAr = club.NameAr,
        LogoUrl = mediaUrlResolver.Resolve(club.LogoUrl),
        Description = club.Description,
        AddressLine = club.AddressLine,
        City = club.City,
        ContactPhone = club.ContactPhone,
        ContactName = club.ContactName,
        ContactEmail = club.ContactEmail,
        Note = club.Note,
        Status = club.Status.ToString(),
        CommissionRate = club.CommissionRate,
        CreatedAt = club.CreatedAt,
    };
}
