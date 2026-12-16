using Microsoft.Extensions.Configuration;

namespace Marmah90.Services.Infrastructure;

/// <summary>
/// Turns whatever a pointer column stores into the URL a client should draw. The row keeps what it owned
/// when the picture was committed; the host comes from configuration, so pointing the bucket at a domain
/// is a setting and not a data migration.
///
/// Three shapes are understood, and anything else comes back untouched:
///   - an object key ("clubs/abc.jpg"): composed against the current public base;
///   - an absolute URL whose path is a media key and whose host is a media host: rebuilt on the current
///     public base, so a row written while the bucket answered on r2.dev draws from the new host without
///     the row being rewritten;
///   - anything else (a path the disk store serves, a URL someone typed into the portal): passed through.
///
/// A value it does not recognise is stale at worst, never broken: the client draws what the row says.
/// </summary>
public class MediaUrlResolver
{
    public const string ConfigurationKey = "Storage:R2:PublicBaseUrl";

    /// <summary>The two prefixes the stores write object keys under. A path outside them is not ours.</summary>
    private static readonly string[] KeyPrefixes = ["clubs/", "users/"];

    private readonly string? _publicBaseUrl;

    public MediaUrlResolver(string? publicBaseUrl)
        => _publicBaseUrl = string.IsNullOrWhiteSpace(publicBaseUrl) ? null : publicBaseUrl.Trim().TrimEnd('/');

    public static MediaUrlResolver FromConfiguration(IConfiguration configuration)
        => new(configuration[ConfigurationKey]);

    public string? Resolve(string? stored)
    {
        if (string.IsNullOrWhiteSpace(stored)) return stored;

        var value = stored.Trim();

        if (!value.Contains("://", StringComparison.Ordinal))
        {
            var key = value.TrimStart('/');
            return _publicBaseUrl is not null && IsMediaKey(key) ? $"{_publicBaseUrl}/{key}" : stored;
        }

        if (!Uri.TryCreate(value, UriKind.Absolute, out var uri)) return stored;

        var path = uri.AbsolutePath.TrimStart('/');
        if (_publicBaseUrl is null || !IsMediaKey(path) || !IsMediaHost(uri.Host)) return stored;

        return $"{_publicBaseUrl}/{path}";
    }

    private static bool IsMediaKey(string path)
        => KeyPrefixes.Any(prefix => path.StartsWith(prefix, StringComparison.OrdinalIgnoreCase));

    /// <summary>A host we wrote the URL with: an r2.dev public host, or the base configured right now.</summary>
    private bool IsMediaHost(string host)
    {
        if (host.EndsWith(".r2.dev", StringComparison.OrdinalIgnoreCase)) return true;
        return _publicBaseUrl is not null
               && Uri.TryCreate(_publicBaseUrl, UriKind.Absolute, out var own)
               && string.Equals(own.Host, host, StringComparison.OrdinalIgnoreCase);
    }
}
