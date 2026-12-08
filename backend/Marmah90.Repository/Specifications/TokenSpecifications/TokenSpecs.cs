using Marmah90.Data.Entities;

namespace Marmah90.Repository.Specifications.TokenSpecifications;

public class RefreshTokenWithSpecs : BaseSpecification<RefreshToken>
{
    // High-entropy random token, safe to look up directly by its hash.
    public RefreshTokenWithSpecs(string tokenHash) : base(x => x.TokenHash == tokenHash)
    {
        AddInclude(x => x.User);
    }

    // A user's refresh tokens that are still usable.
    public RefreshTokenWithSpecs(Guid userId, bool activeOnly, DateTime nowUtc)
        : base(x => x.UserId == userId && (!activeOnly || (x.RevokedAt == null && x.ExpiresAt > nowUtc)))
    {
    }
}

public class PasswordResetTokenWithSpecs : BaseSpecification<PasswordResetToken>
{
    public PasswordResetTokenWithSpecs(string tokenHash) : base(x => x.TokenHash == tokenHash)
    {
        AddInclude(x => x.User);
    }
}

public class PasswordResetTokensOfUserSpecs : BaseSpecification<PasswordResetToken>
{
    // Every reset token of one user, for account deletion.
    public PasswordResetTokensOfUserSpecs(Guid userId) : base(x => x.UserId == userId)
    {
    }
}

public class DeviceTokenWithSpecs : BaseSpecification<DeviceToken>
{
    public DeviceTokenWithSpecs(string fcmToken) : base(x => x.FcmToken == fcmToken)
    {
    }

    public DeviceTokenWithSpecs(Guid userId) : base(x => x.UserId == userId)
    {
    }

    // One round trip for many users, used by the reminder job.
    public DeviceTokenWithSpecs(IReadOnlyCollection<Guid> userIds) : base(x => userIds.Contains(x.UserId))
    {
    }
}
