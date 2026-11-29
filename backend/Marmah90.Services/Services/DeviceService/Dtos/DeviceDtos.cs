namespace Marmah90.Services.Services.DeviceService.Dtos;

public class RegisterDeviceDto
{
    public required string FcmToken { get; init; }
    public required string Platform { get; init; }
}
