using Marmah90.Data.Entities;
using Marmah90.Repository.Specifications.Paginated;

namespace Marmah90.Repository.Specifications.UserSpecifications;

public class UserWithSpecs : BaseSpecification<AppUser>
{
    public UserWithSpecs(Guid id) : base(x => x.Id == id)
    {
    }

    private UserWithSpecs(System.Linq.Expressions.Expression<Func<AppUser, bool>> criteria) : base(criteria)
    {
    }

    // One user, but only if they have booked at this club: the same rule as the list, so a club
    // admin cannot block a player who has never booked with them.
    public static UserWithSpecs InClub(Guid id, Guid clubId)
        => new(x => x.Id == id && x.Bookings.Any(b => b.ClubId == clubId));

    // The staff of one club: the super admin's list of a club's admins.
    public static UserWithSpecs StaffOfClub(Guid clubId)
        => new(x => x.ClubId == clubId && x.Role == Marmah90.Data.Enums.UserRole.CLUB_ADMIN);

    // The club admin's list: only players who have booked at this club. It is the one list in
    // phase B that cannot be solved by a column and a filter, so the join is written out.
    public UserWithSpecs(string? search, PaginationSpecification paging, Guid clubId)
        : base(x => x.Bookings.Any(b => b.ClubId == clubId)
                    && (string.IsNullOrWhiteSpace(search)
                        || x.FullName.Contains(search)
                        || (x.PhoneNumber != null && x.PhoneNumber.Contains(search))
                        || (x.Email != null && x.Email.Contains(search))))
    {
        ApplyOrderBy(x => x.FullName);
        ApplyPaging(paging.Skip, paging.PageSize);
    }
}
