using Marmah90.Services.Abstractions;

namespace Marmah90.Services.Infrastructure;

public class SystemClock : IClock
{
    public DateTime UtcNow => DateTime.UtcNow;
}
