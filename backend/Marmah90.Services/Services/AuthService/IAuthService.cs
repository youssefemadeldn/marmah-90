using Marmah90.Services.Helper;
using Marmah90.Services.Services.AuthService.Dtos;

namespace Marmah90.Services.Services.AuthService;

public interface IAuthService
{
    Task<ServiceResult<AuthResultDto>> RegisterAsync(RegisterDto dto);
    Task<ServiceResult<AuthResultDto>> LoginAsync(LoginDto dto);
    Task<ServiceResult<TokenPairDto>> RefreshAsync(RefreshDto dto);
    Task<ServiceResult> LogoutAsync(RefreshDto dto);
    Task<ServiceResult> ForgotPasswordAsync(ForgotPasswordDto dto);
    Task<ServiceResult> ResetPasswordAsync(ResetPasswordDto dto);
}
