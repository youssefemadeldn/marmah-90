using System.Globalization;
using FluentValidation;
using Marmah90.Services.Helper;
using Marmah90.Services.Resources;
using Marmah90.Services.Services.AnnouncementService.Dtos;
using Marmah90.Services.Services.AuthService.Dtos;
using Marmah90.Services.Services.BookingService.Dtos;
using Marmah90.Services.Services.DeviceService.Dtos;
using Marmah90.Services.Services.SettingsService.Dtos;
using Marmah90.Services.Services.SlotService.Dtos;
using Marmah90.Services.Services.UserService.Dtos;
using Microsoft.Extensions.Localization;

namespace Marmah90.Services.Validators;

internal static class Rules
{
    public static IRuleBuilderOptions<T, string> Name<T>(this IRuleBuilder<T, string> rule, IStringLocalizer<SharedResource> l)
        => rule.NotEmpty().WithMessage(l["Validation.Required"]).MaximumLength(100).WithMessage(l["Validation.TooLong"]);

    public static IRuleBuilderOptions<T, string> Phone<T>(this IRuleBuilder<T, string> rule, IStringLocalizer<SharedResource> l)
        => rule.NotEmpty().WithMessage(l["Validation.Required"])
            .Must(PhoneNormalizer.IsValid).WithMessage(l["Validation.Phone"]);

    public static IRuleBuilderOptions<T, string> EmailAddress<T>(this IRuleBuilder<T, string> rule, IStringLocalizer<SharedResource> l)
        => rule.NotEmpty().WithMessage(l["Validation.Required"])
            .MaximumLength(256).WithMessage(l["Validation.TooLong"])
            .EmailAddress().WithMessage(l["Validation.Email"]);

    public static IRuleBuilderOptions<T, string> Password<T>(this IRuleBuilder<T, string> rule, IStringLocalizer<SharedResource> l)
        => rule.NotEmpty().WithMessage(l["Validation.Required"])
            .MinimumLength(8).WithMessage(l["Validation.Password"])
            .MaximumLength(128).WithMessage(l["Validation.TooLong"]);

    public static IRuleBuilderOptions<T, string> Hhmm<T>(this IRuleBuilder<T, string> rule, IStringLocalizer<SharedResource> l)
        => rule.Must(v => TimeOnly.TryParseExact(v, "HH:mm", CultureInfo.InvariantCulture, DateTimeStyles.None, out _))
            .WithMessage(l["Validation.Time"]);

    public static IRuleBuilderOptions<T, string> Nickname<T>(this IRuleBuilder<T, string> rule, IStringLocalizer<SharedResource> l)
        => rule.NotEmpty().WithMessage(l["Validation.Required"]).Length(3, 20).WithMessage(l["Validation.Range"]);

    public static IRuleBuilderOptions<T, decimal> Price<T>(this IRuleBuilder<T, decimal> rule, IStringLocalizer<SharedResource> l)
        => rule.InclusiveBetween(0m, 100000m).WithMessage(l["Validation.Range"]);
}

public class RegisterDtoValidator : AbstractValidator<RegisterDto>
{
    public RegisterDtoValidator(IStringLocalizer<SharedResource> l)
    {
        RuleFor(x => x.FullName).Name(l);
        RuleFor(x => x.Nickname).Nickname(l);
        RuleFor(x => x.Phone).Phone(l);
        RuleFor(x => x.Email).EmailAddress(l);
        RuleFor(x => x.Password).Password(l);
        RuleFor(x => x.PreferredLanguage!).Must(v => v is "Ar" or "En" or "ar" or "en")
            .When(x => !string.IsNullOrEmpty(x.PreferredLanguage)).WithMessage(l["Validation.Language"]);
    }
}

public class LoginDtoValidator : AbstractValidator<LoginDto>
{
    public LoginDtoValidator(IStringLocalizer<SharedResource> l)
    {
        RuleFor(x => x.Email).NotEmpty().WithMessage(l["Validation.Required"]);
        RuleFor(x => x.Password).NotEmpty().WithMessage(l["Validation.Required"]);
    }
}

public class RefreshDtoValidator : AbstractValidator<RefreshDto>
{
    public RefreshDtoValidator(IStringLocalizer<SharedResource> l)
        => RuleFor(x => x.RefreshToken).NotEmpty().WithMessage(l["Validation.Required"]);
}

public class ForgotPasswordDtoValidator : AbstractValidator<ForgotPasswordDto>
{
    public ForgotPasswordDtoValidator(IStringLocalizer<SharedResource> l)
        => RuleFor(x => x.Email).EmailAddress(l);
}

public class ResetPasswordDtoValidator : AbstractValidator<ResetPasswordDto>
{
    public ResetPasswordDtoValidator(IStringLocalizer<SharedResource> l)
    {
        RuleFor(x => x.Token).NotEmpty().WithMessage(l["Validation.Required"]);
        RuleFor(x => x.NewPassword).Password(l);
    }
}

public class UpdateProfileDtoValidator : AbstractValidator<UpdateProfileDto>
{
    public UpdateProfileDtoValidator(IStringLocalizer<SharedResource> l)
    {
        RuleFor(x => x.FullName).Name(l);
        RuleFor(x => x.Phone).Phone(l);
        RuleFor(x => x.Nickname!).Length(3, 20).WithMessage(l["Validation.Range"]).When(x => !string.IsNullOrEmpty(x.Nickname));
        RuleFor(x => x.PreferredLanguage).Must(v => v is "Ar" or "En" or "ar" or "en").WithMessage(l["Validation.Language"]);
    }
}

public class RegisterDeviceDtoValidator : AbstractValidator<RegisterDeviceDto>
{
    public RegisterDeviceDtoValidator(IStringLocalizer<SharedResource> l)
    {
        RuleFor(x => x.FcmToken).NotEmpty().WithMessage(l["Validation.Required"])
            .MaximumLength(512).WithMessage(l["Validation.TooLong"]);
        RuleFor(x => x.Platform).Must(v => v.Equals("Android", StringComparison.OrdinalIgnoreCase)
                                           || v.Equals("Ios", StringComparison.OrdinalIgnoreCase))
            .WithMessage(l["Validation.Platform"]);
    }
}

public class HoldBookingDtoValidator : AbstractValidator<HoldBookingDto>
{
    public HoldBookingDtoValidator(IStringLocalizer<SharedResource> l)
        => RuleFor(x => x.SlotId).NotEmpty().WithMessage(l["Validation.Required"]);
}

public class CreateAdminBookingDtoValidator : AbstractValidator<CreateAdminBookingDto>
{
    public CreateAdminBookingDtoValidator(IStringLocalizer<SharedResource> l)
    {
        RuleFor(x => x.SlotId).NotEmpty().WithMessage(l["Validation.Required"]);
        RuleFor(x => x.CustomerName).Name(l);
        RuleFor(x => x.CustomerPhone).Phone(l);
    }
}

public class CancelBookingDtoValidator : AbstractValidator<CancelBookingDto>
{
    public CancelBookingDtoValidator(IStringLocalizer<SharedResource> l)
        => RuleFor(x => x.Reason!).MaximumLength(200).When(x => x.Reason is not null).WithMessage(l["Validation.TooLong"]);
}

public class CreateSlotDtoValidator : AbstractValidator<CreateSlotDto>
{
    public CreateSlotDtoValidator(IStringLocalizer<SharedResource> l)
    {
        RuleFor(x => x.Price).Price(l);
        RuleFor(x => x.EndsAt).GreaterThan(x => x.StartsAt).WithMessage(l["Validation.EndAfterStart"]);
    }
}

public class UpdateSlotDtoValidator : AbstractValidator<UpdateSlotDto>
{
    public UpdateSlotDtoValidator(IStringLocalizer<SharedResource> l)
    {
        RuleFor(x => x.Price!.Value).Price(l).When(x => x.Price.HasValue);
        RuleFor(x => x.EndsAt!.Value).GreaterThan(x => x.StartsAt!.Value).WithMessage(l["Validation.EndAfterStart"])
            .When(x => x.StartsAt.HasValue && x.EndsAt.HasValue);
    }
}

public class GenerateSlotsDtoValidator : AbstractValidator<GenerateSlotsDto>
{
    public GenerateSlotsDtoValidator(IStringLocalizer<SharedResource> l)
        => RuleFor(x => x.ToDate).GreaterThanOrEqualTo(x => x.FromDate).WithMessage(l["Validation.DateRange"]);
}

public class BulkPriceDtoValidator : AbstractValidator<BulkPriceDto>
{
    public BulkPriceDtoValidator(IStringLocalizer<SharedResource> l)
    {
        RuleFor(x => x.Price).Price(l);
        RuleFor(x => x.ToDate).GreaterThanOrEqualTo(x => x.FromDate).WithMessage(l["Validation.DateRange"]);
    }
}

public class UpdateSettingsDtoValidator : AbstractValidator<UpdateSettingsDto>
{
    public UpdateSettingsDtoValidator(IStringLocalizer<SharedResource> l)
    {
        RuleFor(x => x.Name).Name(l);
        RuleFor(x => x.NameAr!).MaximumLength(100).When(x => x.NameAr is not null).WithMessage(l["Validation.TooLong"]);
        RuleFor(x => x.OpenTime).Hhmm(l);
        RuleFor(x => x.CloseTime).Hhmm(l);
        RuleFor(x => x.SlotMinutes).InclusiveBetween(15, 480).WithMessage(l["Validation.Range"]);
        RuleFor(x => x.DefaultPrice).Price(l);
        RuleFor(x => x.HoldMinutes).InclusiveBetween(1, 60).WithMessage(l["Validation.Range"]);
        RuleFor(x => x.ContactPhone).Phone(l);
        RuleFor(x => x.ReminderMinutesBefore).InclusiveBetween(5, 1440).WithMessage(l["Validation.Range"]);
        RuleFor(x => x.PlayerCancelMinutes).InclusiveBetween(0, 1440).WithMessage(l["Validation.Range"]);
        RuleFor(x => x.BookingWindowDays!.Value).InclusiveBetween(1, 90).When(x => x.BookingWindowDays.HasValue)
            .WithMessage(l["Validation.Range"]);
        RuleFor(x => x.MaxActiveHoldsPerPlayer!.Value).InclusiveBetween(1, 20).When(x => x.MaxActiveHoldsPerPlayer.HasValue)
            .WithMessage(l["Validation.Range"]);
        RuleFor(x => x.MaxUpcomingBookingsPerPlayer!.Value).InclusiveBetween(1, 50).When(x => x.MaxUpcomingBookingsPerPlayer.HasValue)
            .WithMessage(l["Validation.Range"]);
    }
}

public class CreateAnnouncementDtoValidator : AbstractValidator<CreateAnnouncementDto>
{
    private static bool IsBlank(string? v) => string.IsNullOrWhiteSpace(v);

    public CreateAnnouncementDtoValidator(IStringLocalizer<SharedResource> l)
    {
        RuleFor(x => x.Title).MaximumLength(120).WithMessage(l["Validation.TooLong"]);
        RuleFor(x => x.TitleAr).MaximumLength(120).WithMessage(l["Validation.TooLong"]);
        RuleFor(x => x.Body).MaximumLength(1000).WithMessage(l["Validation.TooLong"]);
        RuleFor(x => x.BodyAr).MaximumLength(1000).WithMessage(l["Validation.TooLong"]);
        // Each language is all or nothing, and at least one language is written.
        RuleFor(x => x).Must(x => IsBlank(x.Title) == IsBlank(x.Body)).WithName("english").WithMessage(l["Validation.Required"]);
        RuleFor(x => x).Must(x => IsBlank(x.TitleAr) == IsBlank(x.BodyAr)).WithName("arabic").WithMessage(l["Validation.Required"]);
        RuleFor(x => x).Must(x => !IsBlank(x.Title) || !IsBlank(x.TitleAr)).WithName("title").WithMessage(l["Validation.Required"]);
        RuleFor(x => x.Type).Must(v => Enum.TryParse<Marmah90.Data.Enums.AnnouncementType>(v, true, out _))
            .WithMessage(l["Validation.Range"]);
        RuleFor(x => x.Audience).Must(v => Enum.TryParse<Marmah90.Data.Enums.AnnouncementAudience>(v, true, out _))
            .WithMessage(l["Validation.Range"]);
    }
}

public class AudiencePreviewRequestDtoValidator : AbstractValidator<AudiencePreviewRequestDto>
{
    public AudiencePreviewRequestDtoValidator(IStringLocalizer<SharedResource> l)
        => RuleFor(x => x.Audience).Must(v => Enum.TryParse<Marmah90.Data.Enums.AnnouncementAudience>(v, true, out _))
            .WithMessage(l["Validation.Range"]);
}

public class NotificationSettingsDtoValidator : AbstractValidator<NotificationSettingsDto>
{
    public NotificationSettingsDtoValidator() { }
}
