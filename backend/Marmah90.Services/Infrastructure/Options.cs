namespace Marmah90.Services.Infrastructure;

public class JwtOptions
{
    public const string Section = "Jwt";
    public string Issuer { get; set; } = "Marmah90";
    public string Audience { get; set; } = "Marmah90.Clients";
    public string Key { get; set; } = string.Empty;
    public int AccessMinutes { get; set; } = 15;
    public int RefreshDays { get; set; } = 30;
}

public class ResendOptions
{
    public const string Section = "Resend";
    public string ApiKey { get; set; } = string.Empty;
    public string From { get; set; } = string.Empty;
}

public class AppLinkOptions
{
    public const string Section = "AppLinks";
    public string PasswordResetUrl { get; set; } = string.Empty;
}

public class FirebaseOptions
{
    public const string Section = "Firebase";
    public string CredentialsPath { get; set; } = string.Empty;
    // Service account JSON passed as a secret env var (Firebase__CredentialsJson). Wins over the path.
    public string CredentialsJson { get; set; } = string.Empty;
}
