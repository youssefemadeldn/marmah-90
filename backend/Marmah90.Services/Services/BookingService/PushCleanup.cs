using Marmah90.Data.Entities;
using Marmah90.Repository.Interfaces;

namespace Marmah90.Services.Services.BookingService;

public static class PushCleanup
{
    // FCM-reported invalid tokens are deleted so they are not retried forever.
    public static async Task DeleteInvalidAsync(
        IUnitOfWork unitOfWork, IReadOnlyList<DeviceToken> devices, IReadOnlyList<string> invalidTokens)
    {
        if (invalidTokens.Count == 0) return;

        var repo = unitOfWork.Repository<DeviceToken, Guid>();
        foreach (var device in devices.Where(d => invalidTokens.Contains(d.FcmToken)))
            repo.Delete(device);

        await unitOfWork.SaveChangesAsync();
    }
}
