using System.Net.Http.Headers;
using System.Net.Http.Json;
using Marmah90.Services.Abstractions;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace Marmah90.Services.Infrastructure;

// Sends through the Resend HTTP API. Without an API key it only logs, so local runs work offline.
public class ResendEmailSender(HttpClient http, IOptions<ResendOptions> options, ILogger<ResendEmailSender> logger)
    : IEmailSender
{
    private readonly ResendOptions _options = options.Value;

    public async Task SendPasswordResetAsync(string toEmail, string fullName, string resetLink, bool arabic,
        CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(_options.ApiKey) || string.IsNullOrWhiteSpace(_options.From))
        {
            logger.LogWarning("Resend is not configured, password reset email for user not sent");
            return;
        }

        var (subject, html) = arabic
            ? ("إعادة تعيين كلمة المرور - مرمى 90",
               $"<div dir=\"rtl\"><p>أهلاً {System.Net.WebUtility.HtmlEncode(fullName)}،</p>" +
               $"<p>اضغط على الرابط لتعيين كلمة مرور جديدة. الرابط صالح لمدة ساعة واحدة.</p>" +
               $"<p><a href=\"{resetLink}\">إعادة تعيين كلمة المرور</a></p></div>")
            : ("Reset your password - Marmah 90",
               $"<p>Hi {System.Net.WebUtility.HtmlEncode(fullName)},</p>" +
               $"<p>Use the link below to set a new password. It is valid for 1 hour.</p>" +
               $"<p><a href=\"{resetLink}\">Reset password</a></p>");

        await SendAsync(toEmail, subject, html, "password reset", ct);
    }

    public async Task SendTemporaryPasswordAsync(string toEmail, string fullName, string clubName,
        string temporaryPassword, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(_options.ApiKey) || string.IsNullOrWhiteSpace(_options.From))
        {
            logger.LogWarning("Resend is not configured, temporary password email for {Club} not sent", clubName);
            return;
        }

        var name = System.Net.WebUtility.HtmlEncode(fullName);
        var club = System.Net.WebUtility.HtmlEncode(clubName);
        var password = System.Net.WebUtility.HtmlEncode(temporaryPassword);
        await SendAsync(toEmail, "Your club admin account - Marmah 90",
            $"<p>Hi {name},</p>" +
            $"<p>An account has been created for you as the admin of {club} on Marmah 90.</p>" +
            $"<p>Sign in with this temporary password and change it from your profile:</p>" +
            $"<p><code>{password}</code></p>", "temporary password", ct);
    }

    private async Task SendAsync(string toEmail, string subject, string html, string kind, CancellationToken ct)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "https://api.resend.com/emails")
        {
            Content = JsonContent.Create(new { from = _options.From, to = new[] { toEmail }, subject, html }),
        };
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", _options.ApiKey);

        using var response = await http.SendAsync(request, ct);
        if (!response.IsSuccessStatusCode)
            logger.LogWarning("Resend returned {StatusCode} for the {Kind} email", (int)response.StatusCode, kind);
    }
}
