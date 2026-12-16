using System.Security.Cryptography;
using Amazon.Runtime;
using Amazon.S3;
using Amazon.S3.Model;
using Marmah90.Services.Abstractions;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Infrastructure;

/// <summary>
/// A club logo in an S3-compatible bucket (Cloudflare R2), behind the same interface as the disk
/// store so the service and the controller do not change. Keys are content-addressed exactly the way
/// the disk file names are: the same picture uploaded twice is one object, and a replaced logo gets a
/// new key instead of being overwritten under a cache that still holds the old one.
/// </summary>
public sealed class R2ClubLogoStore : IClubLogoStore, IDisposable
{
    /// <summary>The configuration section this store reads. Environment variables are the same keys
    /// with __ for :, e.g. Storage__R2__Bucket.</summary>
    public const string Section = "Storage:R2";

    private const string KeyPrefix = "clubs";

    private readonly IAmazonS3 _s3;
    private readonly string _bucket;
    private readonly string _publicBaseUrl;
    private readonly ILogger<R2ClubLogoStore> _logger;

    public R2ClubLogoStore(IConfiguration configuration, ILogger<R2ClubLogoStore> logger)
    {
        _logger = logger;
        var accountId = Required(configuration, "AccountId");
        _bucket = Required(configuration, "Bucket");
        _publicBaseUrl = Required(configuration, "PublicBaseUrl").TrimEnd('/');
        var accessKeyId = Required(configuration, "AccessKeyId");
        var secretAccessKey = Required(configuration, "SecretAccessKey");

        _s3 = new AmazonS3Client(new BasicAWSCredentials(accessKeyId, secretAccessKey), new AmazonS3Config
        {
            ServiceURL = $"https://{accountId}.r2.cloudflarestorage.com",
            // R2 has no regions and wants the bucket in the path, not in the host.
            AuthenticationRegion = "auto",
            ForcePathStyle = true,
            // Only sign a checksum when the operation requires one: the SDK otherwise adds a trailer
            // R2 does not accept on every upload.
            RequestChecksumCalculation = RequestChecksumCalculation.WHEN_REQUIRED,
            ResponseChecksumValidation = ResponseChecksumValidation.WHEN_REQUIRED,
        });
    }

    /// <summary>A bucket keeps nothing on this machine, so the host mounts no static route.</summary>
    public string? LocalRoot => null;

    /// <summary>No local directory: the object is served from the bucket's public URL.</summary>
    public string Root() => throw new NotSupportedException("The bucket store keeps no local files.");

    public async Task<string> SaveAsync(Guid clubId, Stream content, string extension, CancellationToken ct = default)
    {
        // Buffer first: the key contains a hash of the whole file, and the size is capped by the caller.
        using var buffer = new MemoryStream();
        await content.CopyToAsync(buffer, ct);
        var bytes = buffer.ToArray();

        var key = KeyFor(clubId, bytes, extension);
        var url = UrlFor(key);

        try
        {
            await _s3.PutObjectAsync(new PutObjectRequest
            {
                BucketName = _bucket,
                Key = key,
                InputStream = new MemoryStream(bytes),
                ContentType = ContentTypeFor(extension),
                // R2 does not implement streaming (aws-chunked) signature v4 payloads and answers
                // STREAMING-AWS4-HMAC-SHA256-PAYLOAD not implemented. The SDK reaches for it on a
                // PUT unless told otherwise; an unsigned payload over TLS is what R2 wants.
                DisablePayloadSigning = true,
                Headers = { CacheControl = "public, max-age=31536000, immutable" },
            }, ct);
        }
        catch (AmazonS3Exception ex)
        {
            // Loud on purpose. Falling back to the disk would put a logo somewhere nobody backs up
            // and report success, and the club row would point at a file that is not there.
            _logger.LogError(ex, "R2 upload of club logo {Key} to {Bucket} failed", key, _bucket);
            throw;
        }

        _logger.LogInformation("Stored club logo {Key} ({Bytes} bytes) for club {ClubId}", key, bytes.Length, clubId);
        return url;
    }

    /// <summary>The object key for these bytes. Same shape as the disk file name, so a logo that
    /// moves between the two stores keeps its identity.</summary>
    public static string KeyFor(Guid clubId, byte[] bytes, string extension)
    {
        var hash = Convert.ToHexString(SHA256.HashData(bytes))[..16].ToLowerInvariant();
        return $"{KeyPrefix}/{clubId:N}-{hash}.{extension.TrimStart('.')}";
    }

    public string UrlFor(string key) => $"{_publicBaseUrl}/{key.TrimStart('/')}";

    private static string ContentTypeFor(string extension) => extension.TrimStart('.').ToLowerInvariant() switch
    {
        "png" => "image/png",
        "jpg" or "jpeg" => "image/jpeg",
        "webp" => "image/webp",
        _ => "application/octet-stream",
    };

    private static string Required(IConfiguration configuration, string key)
    {
        var value = configuration[$"{Section}:{key}"];
        if (string.IsNullOrWhiteSpace(value))
            throw new InvalidOperationException(
                $"Storage:Provider is 'r2' but {Section}:{key} is not set. " +
                $"Set the {Section.Replace(":", "__")}__{key} variable, or switch Storage__Provider back to 'disk'.");
        return value.Trim();
    }

    public void Dispose() => _s3.Dispose();
}
