using Marmah90.Repository.Specifications.Paginated;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.UserService.Dtos;

namespace Marmah90.Services.Services.UserService;

public interface IUserService
{
    Task<ServiceResult<UserDetailsDto>> GetMeAsync(Guid userId);
    Task<ServiceResult<UserDetailsDto>> UpdateMeAsync(Guid userId, UpdateProfileDto dto);
    Task<ServiceResult<PaginatedResultDto<UserProfileDto>>> ListAsync(string? search, PaginationSpecification paging);
    Task<ServiceResult<UserProfileDto>> BlockAsync(Guid userId, BlockUserDto dto);
}
