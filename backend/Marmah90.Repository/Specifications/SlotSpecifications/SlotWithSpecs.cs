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

    // Slots of one business date, or a date range, with their bookings. A pitch narrows the
    // result to that pitch's slots; the club comes from the global filter.
    public SlotWithSpecs(DateOnly from, DateOnly to, Guid? pitchId = null)
        : base(BuildRangePredicate(from, to, pitchId))
    {
        AddInclude(x => x.Bookings);
        AddInclude("Bookings.User");
        ApplyOrderBy(x => x.StartsAt);
    }

    // Overlap lookup (any slot that intersects the given interval), excluding one slot id. Scoped
    // to one pitch when a pitch is given: an overlap on one pitch is not an overlap on another.
    public SlotWithSpecs(DateTime startsAt, DateTime endsAt, Guid? excludeId, Guid? pitchId = null)
        : base(BuildOverlapPredicate(startsAt, endsAt, excludeId, pitchId))
    {
    }

    // Start times that already exist inside a range, used to keep generation idempotent per pitch.
    public static SlotWithSpecs StartingBetween(DateTime fromUtc, DateTime toUtc, Guid? pitchId = null)
        => new(fromUtc, toUtc, pitchId);

    private SlotWithSpecs(DateTime fromUtc, DateTime toUtc, Guid? pitchId)
        : base(BuildStartingPredicate(fromUtc, toUtc, pitchId))
    {
    }

    private static Expression<Func<Slot, bool>> BuildRangePredicate(DateOnly from, DateOnly to, Guid? pitchId)
        => x => x.BusinessDate >= from && x.BusinessDate <= to
                && (pitchId == null || x.PitchId == pitchId);

    private static Expression<Func<Slot, bool>> BuildOverlapPredicate(
        DateTime startsAt, DateTime endsAt, Guid? excludeId, Guid? pitchId)
        => x => x.StartsAt < endsAt && x.EndsAt > startsAt
                && (excludeId == null || x.Id != excludeId)
                && (pitchId == null || x.PitchId == pitchId);

    private static Expression<Func<Slot, bool>> BuildStartingPredicate(DateTime fromUtc, DateTime toUtc, Guid? pitchId)
        => x => x.StartsAt >= fromUtc && x.StartsAt < toUtc
                && (pitchId == null || x.PitchId == pitchId);
}
