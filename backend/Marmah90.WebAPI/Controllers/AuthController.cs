using Marmah90.Services.Services.AuthService;
using Marmah90.Services.Services.AuthService.Dtos;
using Marmah90.WebAPI.Extensions;
using Marmah90.WebAPI.Helpers;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Marmah90.WebAPI.Controllers;

[Route("api/v{version:apiVersion}/auth")]
[AllowAnonymous]
[EnableRateLimiting(RateLimitingExtension.AuthPolicy)]
public class AuthController(IAuthService authService) : ApiControllerBase
{
    [HttpPost("register")]
    public async Task<IActionResult> Register(RegisterDto dto)
        => new ResultActionResult<AuthResultDto>(await authService.RegisterAsync(dto));

    [HttpPost("login")]
    public async Task<IActionResult> Login(LoginDto dto)
        => new ResultActionResult<AuthResultDto>(await authService.LoginAsync(dto));

    [HttpPost("refresh")]
    public async Task<IActionResult> Refresh(RefreshDto dto)
        => new ResultActionResult<TokenPairDto>(await authService.RefreshAsync(dto));

    [HttpPost("logout")]
    public async Task<IActionResult> Logout(RefreshDto dto)
        => new ResultActionResult(await authService.LogoutAsync(dto));

    [HttpPost("forgot-password")]
    public async Task<IActionResult> ForgotPassword(ForgotPasswordDto dto)
        => new ResultActionResult(await authService.ForgotPasswordAsync(dto));

    [HttpPost("reset-password")]
    public async Task<IActionResult> ResetPassword(ResetPasswordDto dto)
        => new ResultActionResult(await authService.ResetPasswordAsync(dto));
}
