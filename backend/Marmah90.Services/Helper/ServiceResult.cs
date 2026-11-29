namespace Marmah90.Services.Helper;

public class ServiceResult<T>
{
    public bool Success { get; set; }
    public string? Message { get; set; }
    public string? ErrorCode { get; set; }
    public T? Data { get; set; }
    public int StatusCode { get; set; }
    public DateTime Timestamp { get; set; } = DateTime.UtcNow;
    public Dictionary<string, string[]>? Errors { get; set; }
    public PageMeta? Meta { get; set; }

    public static ServiceResult<T> Ok(T data, string message = "Success")
        => new() { Success = true, Data = data, Message = message, StatusCode = 200 };

    public static ServiceResult<T> Ok(T data, PageMeta meta, string message = "Success")
        => new() { Success = true, Data = data, Message = message, StatusCode = 200, Meta = meta };

    public static ServiceResult<T> Created(T data, string message = "Created successfully")
        => new() { Success = true, Data = data, Message = message, StatusCode = 201 };

    public static ServiceResult<T> Fail(string message, string errorCode, int statusCode = 400,
        Dictionary<string, string[]>? errors = null)
        => new() { Success = false, Message = message, ErrorCode = errorCode, StatusCode = statusCode, Errors = errors };

    public static ServiceResult<T> NotFound(string message, string errorCode) => Fail(message, errorCode, 404);
    public static ServiceResult<T> Unauthorized(string message, string errorCode) => Fail(message, errorCode, 401);
    public static ServiceResult<T> Forbidden(string message, string errorCode) => Fail(message, errorCode, 403);
    public static ServiceResult<T> Conflict(string message, string errorCode) => Fail(message, errorCode, 409);

    public static ServiceResult<T> ValidationError(Dictionary<string, string[]> errors,
        string message = "Validation failed", string errorCode = "VALIDATION_FAILED")
        => Fail(message, errorCode, 422, errors);

    public static ServiceResult<T> ServerError(string message = "Internal server error", string errorCode = "SERVER_ERROR")
        => Fail(message, errorCode, 500);
}

public class ServiceResult
{
    public bool Success { get; set; }
    public string? Message { get; set; }
    public string? ErrorCode { get; set; }
    public int StatusCode { get; set; }
    public DateTime Timestamp { get; set; } = DateTime.UtcNow;
    public Dictionary<string, string[]>? Errors { get; set; }

    public static ServiceResult Ok(string message = "Success")
        => new() { Success = true, Message = message, StatusCode = 200 };

    public static ServiceResult Fail(string message, string errorCode, int statusCode = 400,
        Dictionary<string, string[]>? errors = null)
        => new() { Success = false, Message = message, ErrorCode = errorCode, StatusCode = statusCode, Errors = errors };

    public static ServiceResult NotFound(string message, string errorCode) => Fail(message, errorCode, 404);
    public static ServiceResult Unauthorized(string message, string errorCode) => Fail(message, errorCode, 401);
    public static ServiceResult Forbidden(string message, string errorCode) => Fail(message, errorCode, 403);
    public static ServiceResult Conflict(string message, string errorCode) => Fail(message, errorCode, 409);

    public static ServiceResult ValidationError(Dictionary<string, string[]> errors,
        string message = "Validation failed", string errorCode = "VALIDATION_FAILED")
        => Fail(message, errorCode, 422, errors);

    public static ServiceResult ServerError(string message = "Internal server error", string errorCode = "SERVER_ERROR")
        => Fail(message, errorCode, 500);
}

public record PageMeta(int Page, int PageSize, int Total);
