namespace Marmah90.Data.Tenancy;

/// <summary>
/// Which club the current unit of work is answering for, and whether it may see every
/// club's rows.
///
/// It lives in the Data assembly because <c>Marmah90DbContext</c> builds its query
/// filters from it, and the architecture tests forbid Data depending on Repository,
/// Services or WebAPI.
///
/// Two fields, because one is not enough: a club admin request must never see another
/// club's rows, but a player's bookings span clubs, and a background job has to process
/// every club. So a query is either scoped to <see cref="ClubId"/> or cross-tenant, and
/// the filter reads both.
/// </summary>
public interface IClubContext
{
    /// <summary>The club this work belongs to. Empty until something sets it.</summary>
    Guid ClubId { get; }

    /// <summary>True only where reading every club's rows is correct: player paths and jobs.</summary>
    bool IsCrossTenant { get; }

    /// <summary>Sets the club. Called by the request pipeline, the jobs and the tests.</summary>
    void SetClub(Guid clubId);

    /// <summary>Turns the cross-tenant read on or off. Never true for a club admin request.</summary>
    void SetCrossTenant(bool isCrossTenant);
}
