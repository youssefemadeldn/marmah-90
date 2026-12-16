using Amazon.Runtime;
using Amazon.S3;
using Amazon.S3.Model;
using Marmah90.Services.Abstractions;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace Marmah90.Services.Infrastructure;

/// <summary>
/// Presigned uploads and object checks against Cloudflare R2, sharing the settings and the client
/// shape of the club logo store.
/// </summary>
public sealed class R2MediaStore : IMediaStore, IDisposable
{
    private readonly IAmazonS3 _s3;
    private readonly string _bucket;
    private readonly string _publicBaseUrl;

    public R2MediaStore(IConfiguration configuration, ILogger<R2MediaStore> logger)
    {
        var accountId = Required(configuration, "AccountId");
        _bucket = Required(configuration, "Bucket");
        _publicBaseUrl = Required(configuration, "PublicBaseUrl").TrimEnd('/');
        var accessKeyId = Required(configuration, "AccessKeyId");
        var secretAccessKey = Required(configuration, "SecretAccessKey");

        _s3 = new AmazonS3Client(new BasicAWSCredentials(accessKeyId, secretAccessKey), new AmazonS3Config
        {
            ServiceURL = $"https://{accountId}.r2.cloudflarestorage.com",
            AuthenticationRegion = "auto",
            ForcePathStyle = true,
            RequestChecksumCalculation = RequestChecksumCalculation.WHEN_REQUIRED,
            ResponseChecksumValidation = ResponseChecksumValidation.WHEN_REQUIRED,
        });
    }

    public bool SupportsDirectUpload => true;

    public string PublicUrl(string key) => $"{_publicBaseUrl}/{key.TrimStart('/')}";

    public PresignedUpload CreateUpload(string key, string contentType, TimeSpan lifetime)
    {
        var expires = DateTime.UtcNow.Add(lifetime);
        var url = _s3.GetPreSignedURL(new GetPreSignedUrlRequest
        {
            BucketName = _bucket,
            Key = key,
            Verb = HttpVerb.PUT,
            Expires = expires,
            ContentType = contentType,
        });
        return new PresignedUpload(url, key, expires);
    }

    public async Task<StoredObject?> StatAsync(string key, CancellationToken ct = default)
    {
        try
        {
            var meta = await _s3.GetObjectMetadataAsync(new GetObjectMetadataRequest
            {
                BucketName = _bucket,
                Key = key,
            }, ct);

            var head = new byte[16];
            var read = 0;
            using (var ranged = await _s3.GetObjectAsync(new GetObjectRequest
            {
                BucketName = _bucket,
                Key = key,
                ByteRange = new ByteRange(0, 15),
            }, ct))
            {
                read = await ranged.ResponseStream.ReadAsync(head.AsMemory(0, head.Length), ct);
            }

            return new StoredObject(meta.Headers.ContentType, meta.ContentLength, head[..Math.Max(read, 0)]);
        }
        catch (AmazonS3Exception ex) when (ex.StatusCode == System.Net.HttpStatusCode.NotFound)
        {
            return null;
        }
    }

    public async Task DeleteAsync(string key, CancellationToken ct = default)
    {
        await _s3.DeleteObjectAsync(new DeleteObjectRequest { BucketName = _bucket, Key = key }, ct);
    }

    private static string Required(IConfiguration configuration, string key)
    {
        var value = configuration[$"{R2ClubLogoStore.Section}:{key}"];
        if (string.IsNullOrWhiteSpace(value))
            throw new InvalidOperationException(
                $"Storage:Provider is 'r2' but {R2ClubLogoStore.Section}:{key} is not set. " +
                $"Set the {R2ClubLogoStore.Section.Replace(":", "__")}__{key} variable, or switch Storage__Provider back to 'disk'.");
        return value.Trim();
    }

    public void Dispose() => _s3.Dispose();
}

/// <summary>
/// The disk provider has no URL a phone can upload to, so direct upload is refused rather than
/// silently proxied: a caller that asks for a ticket gets an error naming the reason.
/// </summary>
public sealed class NoDirectUploadMediaStore(IClubLogoStore logoStore) : IMediaStore
{
    public bool SupportsDirectUpload => false;

    public string PublicUrl(string key) => $"/{key.TrimStart('/')}";

    public PresignedUpload CreateUpload(string key, string contentType, TimeSpan lifetime)
        => throw new NotSupportedException("Direct upload needs the bucket store; Storage:Provider is 'disk'.");

    public Task<StoredObject?> StatAsync(string key, CancellationToken ct = default)
        => Task.FromResult<StoredObject?>(null);

    public Task DeleteAsync(string key, CancellationToken ct = default) => Task.CompletedTask;
}
