namespace Marmah90.Services.Abstractions;

public interface IEmailSender
{
    Task SendPasswordResetAsync(string toEmail, string fullName, string resetLink, bool arabic, CancellationToken ct = default);
}

public interface IPushSender
{
    // Returns the tokens FCM reported as invalid, so the caller can delete them.
    Task<IReadOnlyList<string>> SendAsync(IReadOnlyCollection<string> fcmTokens, string title, string body,
        IReadOnlyDictionary<string, string> data, CancellationToken ct = default);
}

public interface IJwtTokenService
{
    string CreateAccessToken(Marmah90.Data.Entities.AppUser user);
    int RefreshTokenDays { get; }
}

public interface IClock
{
    DateTime UtcNow { get; }
}
