namespace Marmah90.Services.Helper;

// Stable, non-localized codes. Each is also the resource key of its localized message.
public static class ErrorCodes
{
    public const string SlotNotAvailable = "SLOT_NOT_AVAILABLE";
    public const string HoldExpired = "HOLD_EXPIRED";
    public const string ActiveHoldExists = "ACTIVE_HOLD_EXISTS";
    public const string BookingLimitReached = "BOOKING_LIMIT_REACHED";
    public const string BookingWindowExceeded = "BOOKING_WINDOW_EXCEEDED";
    public const string CancelWindowClosed = "CANCEL_WINDOW_CLOSED";
    public const string CancelSlotStarted = "CANCEL_SLOT_STARTED";
    public const string BookingNotCancellable = "BOOKING_NOT_CANCELLABLE";
    public const string UserBlocked = "USER_BLOCKED";
    public const string SlotHasActiveBooking = "SLOT_HAS_ACTIVE_BOOKING";
    public const string SlotOverlap = "SLOT_OVERLAP";
    public const string AnnouncementRateLimited = "ANNOUNCEMENT_RATE_LIMITED";
    public const string AnnouncementCooldown = "ANNOUNCEMENT_COOLDOWN";
    public const string AnnouncementNotCancellable = "ANNOUNCEMENT_NOT_CANCELLABLE";
    public const string NotFound = "NOT_FOUND";
    public const string MediaUnsupportedType = "MEDIA_UNSUPPORTED_TYPE";
    public const string MediaTooLarge = "MEDIA_TOO_LARGE";
    public const string MediaKeyNotOwned = "MEDIA_KEY_NOT_OWNED";
    public const string MediaQuotaExceeded = "MEDIA_QUOTA_EXCEEDED";
    public const string MediaRateLimited = "MEDIA_RATE_LIMITED";
    public const string MediaDirectUploadUnavailable = "MEDIA_DIRECT_UPLOAD_UNAVAILABLE";
    public const string ValidationFailed = "VALIDATION_FAILED";
    public const string InvalidCredentials = "AUTH_INVALID_CREDENTIALS";
    public const string AccountLocked = "AUTH_ACCOUNT_LOCKED";
    public const string EmailExists = "AUTH_EMAIL_EXISTS";
    public const string RegisterFailed = "AUTH_REGISTER_FAILED";
    public const string InvalidRefreshToken = "AUTH_INVALID_REFRESH_TOKEN";
    public const string InvalidResetToken = "AUTH_INVALID_RESET_TOKEN";
    public const string AccountDeleted = "ACCOUNT_DELETED";
    public const string AccountDeleteAdminRefused = "ACCOUNT_DELETE_ADMIN_REFUSED";
    public const string ServerError = "SERVER_ERROR";
}
