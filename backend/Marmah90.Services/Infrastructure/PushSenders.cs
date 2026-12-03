using FirebaseAdmin;
using FirebaseAdmin.Messaging;
using Google.Apis.Auth.OAuth2;
using Marmah90.Services.Abstractions;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace Marmah90.Services.Infrastructure;

public class NoOpPushSender(ILogger<NoOpPushSender> logger) : IPushSender
{
    public Task<PushResult> SendAsync(IReadOnlyCollection<string> fcmTokens, string title, string body,
        IReadOnlyDictionary<string, string> data, CancellationToken ct = default)
    {
        logger.LogWarning("Firebase is not configured, push to {Count} device(s) skipped", fcmTokens.Count);
        return Task.FromResult(new PushResult([], fcmTokens.Count));
    }

    public Task SendToTopicAsync(string topic, IReadOnlyDictionary<string, string> data, CancellationToken ct = default)
    {
        logger.LogWarning("Firebase is not configured, topic push to {Topic} skipped", topic);
        return Task.CompletedTask;
    }
}

public class FcmPushSender : IPushSender
{
    private readonly FirebaseMessaging _messaging;
    private readonly ILogger<FcmPushSender> _logger;

    public FcmPushSender(IOptions<FirebaseOptions> options, ILogger<FcmPushSender> logger)
    {
        _logger = logger;
        var app = FirebaseApp.DefaultInstance ?? FirebaseApp.Create(new AppOptions
        {
            Credential = (string.IsNullOrWhiteSpace(options.Value.CredentialsJson)
                ? CredentialFactory.FromFile<ServiceAccountCredential>(options.Value.CredentialsPath)
                : CredentialFactory.FromJson<ServiceAccountCredential>(options.Value.CredentialsJson)).ToGoogleCredential(),
        });
        _messaging = FirebaseMessaging.GetMessaging(app);
    }

    public async Task<PushResult> SendAsync(IReadOnlyCollection<string> fcmTokens, string title, string body,
        IReadOnlyDictionary<string, string> data, CancellationToken ct = default)
    {
        if (fcmTokens.Count == 0) return PushResult.Empty;

        var message = new MulticastMessage
        {
            Tokens = fcmTokens.ToList(),
            Notification = new Notification { Title = title, Body = body },
            Data = data.ToDictionary(x => x.Key, x => x.Value),
        };

        var response = await _messaging.SendEachForMulticastAsync(message, ct);
        var invalid = new List<string>();
        var tokens = fcmTokens.ToList();
        for (var i = 0; i < response.Responses.Count; i++)
        {
            var error = response.Responses[i].Exception;
            if (error is null) continue;
            var code = error.MessagingErrorCode;
            _logger.LogWarning("Push to a device failed: {Code} {Message}", code, error.Message);
            // Only a token FCM says is no longer registered is safe to delete.
            // InvalidArgument can also mean a bad request, so it never deletes a token.
            if (code == MessagingErrorCode.Unregistered) invalid.Add(tokens[i]);
        }

        _logger.LogInformation("Push sent: {Success} ok, {Failure} failed", response.SuccessCount, response.FailureCount);
        return new PushResult(invalid, response.FailureCount);
    }

    public async Task SendToTopicAsync(string topic, IReadOnlyDictionary<string, string> data, CancellationToken ct = default)
    {
        // Data-only: no Notification payload, so nothing pops on screen; apps refetch in the background.
        var message = new Message
        {
            Topic = topic,
            Data = data.ToDictionary(x => x.Key, x => x.Value),
        };
        await _messaging.SendAsync(message, ct);
        _logger.LogInformation("Topic push sent to {Topic}", topic);
    }
}
