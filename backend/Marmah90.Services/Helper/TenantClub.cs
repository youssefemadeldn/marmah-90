using Marmah90.Data.Entities;

namespace Marmah90.Services.Helper;

/// <summary>
/// The club a row belongs to. The tenant columns are nullable in the model until the
/// enforcement migration makes them required, and a row that reached a service with no club
/// is a data fault rather than a valid state: it fails loudly here instead of silently
/// reading another club's settings.
/// </summary>
internal static class TenantClub
{
    public static Guid Of(Slot slot) => slot.ClubId ?? throw Missing(nameof(Slot), slot.Id);

    public static Guid Of(Booking booking) => booking.ClubId ?? throw Missing(nameof(Booking), booking.Id);

    public static Guid Of(Pitch pitch) => pitch.ClubId;

    public static Guid Of(Announcement announcement) => announcement.ClubId ?? throw Missing(nameof(Announcement), announcement.Id);

    private static InvalidOperationException Missing(string entity, Guid id)
        => new($"{entity} {id} has no club. Every operational row belongs to a club.");
}
