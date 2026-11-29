namespace Marmah90.WebAPI.Middleware;

public class NotFoundException(string message) : Exception(message);

public class ValidationException(Dictionary<string, string[]> errors) : Exception("Validation failed")
{
    public Dictionary<string, string[]> Errors { get; } = errors;
}
