using Marmah90.Repository.Specifications.Paginated;
using Marmah90.Services.Helper;
using Marmah90.Services.Services.BookingService.Dtos;

namespace Marmah90.Services.Services.BookingService;

public interface IBookingService
{
    // Player
    Task<ServiceResult<BookingDetailsDto>> HoldAsync(Guid userId, HoldBookingDto dto);
    Task<ServiceResult<BookingDetailsDto>> ConfirmAsync(Guid userId, Guid bookingId);
    Task<ServiceResult<BookingDetailsDto>> CancelAsync(Guid userId, Guid bookingId);
    Task<ServiceResult<BookingDetailsDto>> GetAsync(Guid userId, Guid bookingId);
    Task<ServiceResult<PaginatedResultDto<BookingProfileDto>>> GetMineAsync(
        Guid userId, bool upcoming, PaginationSpecification paging);

    // Admin
    Task<ServiceResult<PaginatedResultDto<AdminBookingProfileDto>>> ListAsync(
        DateOnly? date, string? status, string? search, PaginationSpecification paging);
    Task<ServiceResult<AdminBookingDetailsDto>> GetAdminAsync(Guid bookingId);
    Task<ServiceResult<AdminBookingDetailsDto>> CreateAsync(CreateAdminBookingDto dto);
    Task<ServiceResult<AdminBookingDetailsDto>> AdminCancelAsync(Guid adminUserId, Guid bookingId, CancelBookingDto dto);
}
