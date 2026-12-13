using Marmah90.Data.Entities;

namespace Marmah90.Services.Helper;

/// <summary>
/// The club a row belongs to, read off the row rather than off the request. A player has no club
/// of their own and a job serves every club, so the row is the only trustworthy source: the slot
/// decides which club's settings a hold is judged against, and the announcement decides its own
/// audience.
/// </summary>
internal static class TenantClub
{
    public static Guid Of(Slot slot) => slot.ClubId;

    public static Guid Of(Booking booking) => booking.ClubId;

    public static Guid Of(Pitch pitch) => pitch.ClubId;

    public static Guid Of(Announcement announcement) => announcement.ClubId;
}
