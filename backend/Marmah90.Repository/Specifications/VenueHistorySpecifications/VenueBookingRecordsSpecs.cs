using Marmah90.Data.Entities;
using Marmah90.Repository.Specifications.Paginated;

namespace Marmah90.Repository.Specifications.VenueHistorySpecifications;

public class VenueBookingRecordsSpecs : BaseSpecification<VenueBookingRecord>
{
    // Every record on the given business days, for the venue's own numbers.
    public VenueBookingRecordsSpecs(DateOnly from, DateOnly to)
        : base(x => x.BusinessDate >= from && x.BusinessDate <= to)
        => ApplyOrderBy(x => x.BusinessDate);
}
