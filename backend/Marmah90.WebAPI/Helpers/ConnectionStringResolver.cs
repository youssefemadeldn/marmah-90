using System.Text.RegularExpressions;
using Npgsql;

namespace Marmah90.WebAPI.Helpers;

public static partial class ConnectionStringResolver
{
    // Configured value first, then a DATABASE_URL style variable (postgres://user:pass@host:port/db).
    public static string Resolve(IConfiguration configuration)
    {
        var configured = configuration.GetConnectionString("Marmah90DB");
        var raw = !string.IsNullOrWhiteSpace(configured)
            ? configured
            : FromUrl(Environment.GetEnvironmentVariable("DATABASE_URL"))
              ?? throw new InvalidOperationException(
                  "No database connection. Set ConnectionStrings:Marmah90DB (user-secrets) or DATABASE_URL.");

        var builder = new NpgsqlConnectionStringBuilder(raw);
        if (builder.MinPoolSize == 0) builder.MinPoolSize = 5;
        builder.MaxPoolSize = Math.Max(builder.MaxPoolSize, 1);
        return builder.ConnectionString;
    }

    public static string Mask(string connectionString)
        => PasswordPattern().Replace(connectionString, "Password=***");

    private static string? FromUrl(string? url)
    {
        if (string.IsNullOrWhiteSpace(url)) return null;
        var uri = new Uri(url);
        var userInfo = uri.UserInfo.Split(':', 2);
        return new NpgsqlConnectionStringBuilder
        {
            Host = uri.Host,
            Port = uri.Port > 0 ? uri.Port : 5432,
            Database = uri.AbsolutePath.TrimStart('/'),
            Username = Uri.UnescapeDataString(userInfo[0]),
            Password = userInfo.Length > 1 ? Uri.UnescapeDataString(userInfo[1]) : null,
        }.ConnectionString;
    }

    [GeneratedRegex("Password=[^;]*", RegexOptions.IgnoreCase)]
    private static partial Regex PasswordPattern();
}
