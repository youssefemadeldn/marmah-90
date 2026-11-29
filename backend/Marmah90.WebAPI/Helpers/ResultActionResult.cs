using Marmah90.Services.Helper;
using Microsoft.AspNetCore.Mvc;

namespace Marmah90.WebAPI.Helpers;

public class ResultActionResult<T>(ServiceResult<T> result) : ObjectResult(result)
{
    public override Task ExecuteResultAsync(ActionContext context)
    {
        StatusCode = result.StatusCode;
        return base.ExecuteResultAsync(context);
    }
}

public class ResultActionResult(ServiceResult result) : ObjectResult(result)
{
    public override Task ExecuteResultAsync(ActionContext context)
    {
        StatusCode = result.StatusCode;
        return base.ExecuteResultAsync(context);
    }
}

public static class PagedResult
{
    // Lists go out as data: [...] plus meta: { page, pageSize, total }, as the API list in the design doc says.
    public static ResultActionResult<IReadOnlyList<T>> From<T>(ServiceResult<PaginatedResultDto<T>> paged)
    {
        var mapped = paged.Success
            ? ServiceResult<IReadOnlyList<T>>.Ok(paged.Data!.Items,
                new PageMeta(paged.Data.Page, paged.Data.PageSize, paged.Data.Total), paged.Message ?? "Success")
            : ServiceResult<IReadOnlyList<T>>.Fail(paged.Message ?? string.Empty, paged.ErrorCode ?? ErrorCodes.ServerError,
                paged.StatusCode, paged.Errors);
        return new ResultActionResult<IReadOnlyList<T>>(mapped);
    }
}
