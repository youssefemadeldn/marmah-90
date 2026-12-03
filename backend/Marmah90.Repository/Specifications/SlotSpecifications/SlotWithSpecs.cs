using System.Linq.Expressions;
using Marmah90.Data.Entities;

namespace Marmah90.Repository.Specifications.SlotSpecifications;

public class SlotWithSpecs : BaseSpecification<Slot>
{
    public SlotWithSpecs(Guid id) : base(x => x.Id == id)
    {
        AddInclude(x => x.Bookings);
        AddInclude("Bookings.User");
    }

    // Slots of one business date, or a date range, with their bookings.
    public SlotWithSpecs(DateOnly from, DateOnly to) : base(BuildRangePredicate(from, to))
    {
        AddInclude(x => x.Bookings);
        AddInclude("Bookings.User");
        ApplyOrderBy(x => x.StartsAt);
    }

    // Overlap lookup (any slot that intersects the given interval), excluding one slot id.
    public SlotWithSpecs(DateTime startsAt, DateTime endsAt, Guid? excludeId)
        : base(x => x.StartsAt < endsAt && x.EndsAt > startsAt && (excludeId == null || x.Id != excludeId))
    {
    }

    // Start times that already exist inside a range, used to keep generation idempotent.
    public static SlotWithSpecs StartingBetween(DateTime fromUtc, DateTime toUtc) => new(fromUtc, toUtc);

    private SlotWithSpecs(DateTime fromUtc, DateTime toUtc) : base(x => x.StartsAt >= fromUtc && x.StartsAt < toUtc)
    {
    }

    private static Expression<Func<Slot, bool>> BuildRangePredicate(DateOnly from, DateOnly to)
        => x => x.BusinessDate >= from && x.BusinessDate <= to;
}
