namespace Marmah90.WebAPI.Helpers;

/// <summary>
/// The launch club the request pipeline answers for. Phase B has no club claim in the
/// token yet, so the id comes from configuration; phase C replaces this with the claim.
/// </summary>
public sealed class TenancyOptions
{
    public const string Section = "Tenancy";

    public Guid LaunchClubId { get; set; }

    public Guid LaunchPitchId { get; set; }
}
