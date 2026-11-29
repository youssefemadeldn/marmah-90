using FluentAssertions;
using Xunit;

namespace Marmah90.WebAPI.Tests.Unit;

public class PushSenderGuardTests
{
    // The app registers FCM registration tokens. Sending them as installation IDs (Fids) makes FCM
    // reject every device, which once made pushes fail silently and deleted valid tokens.
    [Fact]
    public void FcmSender_sends_registration_tokens_and_deletes_only_unregistered()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (dir is not null && !File.Exists(Path.Combine(dir.FullName, "Marmah90.Services", "Infrastructure", "PushSenders.cs")))
            dir = dir.Parent;
        dir.Should().NotBeNull();
        var source = File.ReadAllText(Path.Combine(dir!.FullName, "Marmah90.Services", "Infrastructure", "PushSenders.cs"));

        source.Should().Contain("Tokens = fcmTokens.ToList()");
        source.Should().NotContain("Fids =");
        source.Should().NotContain("MessagingErrorCode.InvalidArgument");
    }
}
