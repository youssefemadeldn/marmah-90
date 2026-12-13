namespace Marmah90.Repository.Repositories;

/// <summary>
/// A club has no settings row. Named, because the alternative is a settings row from another
/// club being returned quietly, and the caller has to be able to tell those two apart.
/// </summary>
public sealed class ClubSettingsNotFoundException(Guid clubId)
    : Exception($"No pitch settings row exists for club {clubId}.");

/// <summary>A club has no active pitch, so it cannot have slots.</summary>
public sealed class ClubPitchNotFoundException(Guid clubId)
    : Exception($"No active pitch exists for club {clubId}.");
