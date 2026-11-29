using Marmah90.Data.Entities;
using Marmah90.Repository.Specifications.Paginated;

namespace Marmah90.Repository.Specifications.UserSpecifications;

public class UserWithSpecs : BaseSpecification<AppUser>
{
    public UserWithSpecs(Guid id) : base(x => x.Id == id)
    {
    }

    public UserWithSpecs(string? search, PaginationSpecification paging)
        : base(x => string.IsNullOrWhiteSpace(search)
                    || x.FullName.Contains(search)
                    || (x.PhoneNumber != null && x.PhoneNumber.Contains(search))
                    || (x.Email != null && x.Email.Contains(search)))
    {
        ApplyOrderBy(x => x.FullName);
        ApplyPaging(paging.Skip, paging.PageSize);
    }
}
