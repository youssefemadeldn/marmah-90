using Marmah90.Services.Abstractions;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Infrastructure;

/// <summary>
/// A club logo on the local disk, behind the interface so a bucket can replace it without touching
/// the service or the controller. Files are content-addressed by a hash of the bytes, so two
/// uploads of the same picture are one file and a replaced logo gets a new name instead of being
/// overwritten under a cache that still holds the old one.
/// </summary>
public class DiskClubLogoStore(IConfiguration configuration, ILogger<DiskClubLogoStore> logger) : IClubLogoStore
{
    public const string DefaultRelativePath = "media/clubs";

    public async Task<string> SaveAsync(Guid clubId, Stream content, string extension, CancellationToken ct = default)
    {
        var root = Root();
        Directory.CreateDirectory(root);

        // Buffer first: the hash has to be of the whole file, and the size is capped by the caller.
        using var buffer = new MemoryStream();
        await content.CopyToAsync(buffer, ct);
        var bytes = buffer.ToArray();

        var hash = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(bytes))[..16].ToLowerInvariant();
        var fileName = $"{clubId:N}-{hash}.{extension}";
        var path = Path.Combine(root, fileName);

        if (!File.Exists(path))
        {
            await File.WriteAllBytesAsync(path, bytes, ct);
            logger.LogInformation("Stored club logo {File} ({Bytes} bytes) for club {ClubId}", fileName, bytes.Length, clubId);
        }

        return $"/{DefaultRelativePath}/{fileName}";
    }

    public string Root()
    {
        var configured = configuration["Storage:ClubLogoPath"];
        return string.IsNullOrWhiteSpace(configured)
            ? Path.Combine(AppContext.BaseDirectory, DefaultRelativePath)
            : configured;
    }

    /// <summary>The host serves this directory, so the store is the one that says where it is.</summary>
    public string? LocalRoot => Root();
}
