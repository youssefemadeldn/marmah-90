namespace Marmah90.Repository.Specifications.Paginated;

public class PaginationSpecification
{
    private const int MaxPageSize = 50;
    private int _pageSize = 20;
    private int _pageIndex = 1;

    public int PageIndex
    {
        get => _pageIndex;
        set => _pageIndex = value < 1 ? 1 : value;
    }

    public int PageSize
    {
        get => _pageSize;
        set => _pageSize = value < 1 ? 20 : Math.Min(value, MaxPageSize);
    }

    public int Skip => (PageIndex - 1) * PageSize;
}
