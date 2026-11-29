using Asp.Versioning;
using Marmah90.Repository.Specifications.Paginated;
using Microsoft.AspNetCore.Mvc;

namespace Marmah90.WebAPI.Controllers;

[ApiController]
[ApiVersion("1.0")]
[Route("api/v{version:apiVersion}")]
public abstract class ApiControllerBase : ControllerBase
{
    protected static PaginationSpecification Paging(int? page, int? pageSize)
        => new() { PageIndex = page ?? 1, PageSize = pageSize ?? 20 };
}
