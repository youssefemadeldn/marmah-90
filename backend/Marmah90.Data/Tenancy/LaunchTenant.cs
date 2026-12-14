namespace Marmah90.Data.Tenancy;

/// <summary>
/// The launch tenant, in one place. The migration that points the existing rows at a club,
/// the seeder and the configuration all read these values, so they cannot drift apart.
///
/// The ids are fixed on purpose: they are written into the database by a migration, so they
/// have to be the same value in every environment and on every run.
/// </summary>
public static class LaunchTenant
{
    public static readonly Guid ClubId = Guid.Parse("3f7c1a52-9b4e-4d3a-8c11-6a0b5e2d7001");

    public static readonly Guid PitchId = Guid.Parse("3f7c1a52-9b4e-4d3a-8c11-6a0b5e2d7002");

    public const string Name = "Kafr El Regalt Club";

    public const string NameAr = "كفر الرجالات";

    public const string ContactPhone = "0112 4505002";

    // Kept for the seed migration that wrote them; the settings row no longer carries a name.
    public const string PitchName = "Main pitch";

    public const string PitchNameAr = "الملعب الرئيسي";
}
