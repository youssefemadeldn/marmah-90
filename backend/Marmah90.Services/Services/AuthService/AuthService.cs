using Marmah90.Data.Entities;
using Marmah90.Data.Enums;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Specifications.TokenSpecifications;
using Marmah90.Services.Abstractions;
using Marmah90.Services.Helper;
using Marmah90.Services.Infrastructure;
using Marmah90.Services.Resources;
using Marmah90.Services.Services.AuthService.Dtos;
using Marmah90.Services.Services.UserService;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace Marmah90.Services.Services.AuthService;

public class AuthService(
    UserManager<AppUser> userManager,
    IUnitOfWork unitOfWork,
    IJwtTokenService jwtTokenService,
    IEmailSender emailSender,
    IClock clock,
    IOptions<AppLinkOptions> links,
    ILogger<AuthService> logger,
    IStringLocalizer<SharedResource> localizer,
    MediaUrlResolver mediaUrlResolver) : IAuthService
{
    private static readonly TimeSpan ResetTokenLifetime = TimeSpan.FromHours(1);

    public async Task<ServiceResult<AuthResultDto>> RegisterAsync(RegisterDto dto)
    {
        logger.LogInformation("Registering a new player");

        var email = dto.Email.Trim();
        if (await userManager.FindByEmailAsync(email) is not null)
            return ServiceResult<AuthResultDto>.Conflict(localizer[ErrorCodes.EmailExists], ErrorCodes.EmailExists);

        var language = Enum.TryParse<AppLanguage>(dto.PreferredLanguage, true, out var parsed) ? parsed : AppLanguage.Ar;
        var user = new AppUser
        {
            Id = Guid.NewGuid(),
            UserName = email,
            Email = email,
            EmailConfirmed = true,
            FullName = dto.FullName.Trim(),
            Nickname = dto.Nickname.Trim(),
            PhoneNumber = PhoneNormalizer.Normalize(dto.Phone),
            Role = UserRole.PLAYER,
            PreferredLanguage = language,
            CreatedAt = clock.UtcNow,
        };

        var created = await userManager.CreateAsync(user, dto.Password);
        if (!created.Succeeded)
        {
            var errors = new Dictionary<string, string[]>
            {
                ["password"] = created.Errors.Select(e => e.Description).ToArray(),
            };
            return ServiceResult<AuthResultDto>.Fail(
                localizer[ErrorCodes.RegisterFailed], ErrorCodes.RegisterFailed, 422, errors);
        }

        return ServiceResult<AuthResultDto>.Created(await IssueAsync(user));
    }

    public async Task<ServiceResult<AuthResultDto>> LoginAsync(LoginDto dto)
    {
        var user = await userManager.FindByEmailAsync(dto.Email.Trim());

        // Unknown email and wrong password share one code on purpose.
        if (user is null)
            return ServiceResult<AuthResultDto>.Unauthorized(
                localizer[ErrorCodes.InvalidCredentials], ErrorCodes.InvalidCredentials);

        if (await userManager.IsLockedOutAsync(user))
            return ServiceResult<AuthResultDto>.Forbidden(localizer[ErrorCodes.AccountLocked], ErrorCodes.AccountLocked);

        if (!await userManager.CheckPasswordAsync(user, dto.Password))
        {
            await userManager.AccessFailedAsync(user);
            logger.LogWarning("Failed login for user {UserId}", user.Id);
            return ServiceResult<AuthResultDto>.Unauthorized(
                localizer[ErrorCodes.InvalidCredentials], ErrorCodes.InvalidCredentials);
        }

        if (user.IsBlocked)
            return ServiceResult<AuthResultDto>.Forbidden(localizer[ErrorCodes.UserBlocked], ErrorCodes.UserBlocked);

        await userManager.ResetAccessFailedCountAsync(user);
        return ServiceResult<AuthResultDto>.Ok(await IssueAsync(user));
    }

    public async Task<ServiceResult<TokenPairDto>> RefreshAsync(RefreshDto dto)
    {
        var now = clock.UtcNow;
        var repo = unitOfWork.Repository<RefreshToken, Guid>();
        var stored = await repo.GetByIdWithSpecAsync(new RefreshTokenWithSpecs(TokenHasher.Hash(dto.RefreshToken)));

        if (stored is null || stored.RevokedAt is not null || stored.ExpiresAt <= now)
            return ServiceResult<TokenPairDto>.Unauthorized(
                localizer[ErrorCodes.InvalidRefreshToken], ErrorCodes.InvalidRefreshToken);

        if (stored.User.IsBlocked)
            return ServiceResult<TokenPairDto>.Forbidden(localizer[ErrorCodes.UserBlocked], ErrorCodes.UserBlocked);

        // Rotation: the old token dies, a new pair is issued in one save.
        stored.RevokedAt = now;
        var pair = await CreateTokensAsync(stored.User);
        return ServiceResult<TokenPairDto>.Ok(pair);
    }

    public async Task<ServiceResult> LogoutAsync(RefreshDto dto)
    {
        var stored = await unitOfWork.Repository<RefreshToken, Guid>()
            .GetByIdWithSpecAsync(new RefreshTokenWithSpecs(TokenHasher.Hash(dto.RefreshToken)));
        if (stored is { RevokedAt: null })
        {
            stored.RevokedAt = clock.UtcNow;
            await unitOfWork.SaveChangesAsync();
        }

        return ServiceResult.Ok();
    }

    public async Task<ServiceResult> ForgotPasswordAsync(ForgotPasswordDto dto)
    {
        logger.LogInformation("Password reset requested");

        var user = await userManager.FindByEmailAsync(dto.Email.Trim());
        if (user is not null && !user.IsBlocked)
        {
            var raw = TokenHasher.NewToken();
            await unitOfWork.Repository<PasswordResetToken, Guid>().AddAsync(new PasswordResetToken
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                TokenHash = TokenHasher.Hash(raw),
                ExpiresAt = clock.UtcNow.Add(ResetTokenLifetime),
                CreatedAt = clock.UtcNow,
            });
            await unitOfWork.SaveChangesAsync();

            try
            {
                var link = $"{links.Value.PasswordResetUrl}?token={Uri.EscapeDataString(raw)}";
                await emailSender.SendPasswordResetAsync(
                    user.Email!, user.FullName, link, user.PreferredLanguage == AppLanguage.Ar);
            }
            catch (Exception ex)
            {
                // A send failure is logged and never changes the reply, so the endpoint leaks nothing.
                logger.LogWarning(ex, "Password reset email failed for user {UserId}", user.Id);
            }
        }

        // Same reply whether or not the email exists.
        return ServiceResult.Ok();
    }

    public async Task<ServiceResult> ResetPasswordAsync(ResetPasswordDto dto)
    {
        var now = clock.UtcNow;
        var repo = unitOfWork.Repository<PasswordResetToken, Guid>();
        var stored = await repo.GetByIdWithSpecAsync(new PasswordResetTokenWithSpecs(TokenHasher.Hash(dto.Token)));

        if (stored is null || stored.UsedAt is not null || stored.ExpiresAt <= now)
            return ServiceResult.Fail(localizer[ErrorCodes.InvalidResetToken], ErrorCodes.InvalidResetToken);

        await using var transaction = await unitOfWork.BeginTransactionAsync();
        try
        {
            var user = stored.User;
            var identityToken = await userManager.GeneratePasswordResetTokenAsync(user);
            var result = await userManager.ResetPasswordAsync(user, identityToken, dto.NewPassword);
            if (!result.Succeeded)
            {
                await transaction.RollbackAsync();
                var errors = new Dictionary<string, string[]>
                {
                    ["newPassword"] = result.Errors.Select(e => e.Description).ToArray(),
                };
                return ServiceResult.Fail(localizer[ErrorCodes.ValidationFailed], ErrorCodes.ValidationFailed, 422, errors);
            }

            stored.UsedAt = now;
            await userManager.ResetAccessFailedCountAsync(user);
            await userManager.SetLockoutEndDateAsync(user, null);

            var active = await unitOfWork.Repository<RefreshToken, Guid>()
                .ListAllWithSpecAsync(new RefreshTokenWithSpecs(user.Id, activeOnly: true, now));
            foreach (var token in active) token.RevokedAt = now;

            await unitOfWork.SaveChangesAsync();
            await transaction.CommitAsync();
            return ServiceResult.Ok();
        }
        catch
        {
            await transaction.RollbackAsync();
            throw;
        }
    }

    private async Task<AuthResultDto> IssueAsync(AppUser user)
    {
        var pair = await CreateTokensAsync(user);
        return new AuthResultDto
        {
            AccessToken = pair.AccessToken,
            RefreshToken = pair.RefreshToken,
            User = UserMapper.ToDetails(user, mediaUrlResolver),
            Club = await ClubOfAsync(user),
        };
    }

    // The same row the token's club claim comes from, so the payload and the claim
    // cannot disagree.
    private async Task<ClubSummaryDto?> ClubOfAsync(AppUser user)
    {
        if (user.ClubId is not { } clubId) return null;

        var club = await unitOfWork.Repository<Club, Guid>().GetByIdAsync(clubId);
        return club is null
            ? null
            : new ClubSummaryDto
            {
                Id = club.Id,
                Name = club.Name,
                NameAr = club.NameAr,
                LogoUrl = mediaUrlResolver.Resolve(club.LogoUrl),
                Status = club.Status.ToString(),
            };
    }

    private async Task<TokenPairDto> CreateTokensAsync(AppUser user)
    {
        var raw = TokenHasher.NewToken();
        await unitOfWork.Repository<RefreshToken, Guid>().AddAsync(new RefreshToken
        {
            Id = Guid.NewGuid(),
            UserId = user.Id,
            TokenHash = TokenHasher.Hash(raw),
            ExpiresAt = clock.UtcNow.AddDays(jwtTokenService.RefreshTokenDays),
            CreatedAt = clock.UtcNow,
        });
        await unitOfWork.SaveChangesAsync();

        return new TokenPairDto { AccessToken = jwtTokenService.CreateAccessToken(user), RefreshToken = raw };
    }
}
