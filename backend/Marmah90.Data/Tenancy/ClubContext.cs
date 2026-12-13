namespace Marmah90.Data.Tenancy;

/// <summary>
/// One instance per scope, so two requests never share state and a club set on one
/// request cannot leak into the next.
/// </summary>
public sealed class ClubContext : IClubContext
{
    public Guid ClubId { get; private set; }

    public bool IsCrossTenant { get; private set; }

    public void SetClub(Guid clubId) => ClubId = clubId;

    public void SetCrossTenant(bool isCrossTenant) => IsCrossTenant = isCrossTenant;
}
