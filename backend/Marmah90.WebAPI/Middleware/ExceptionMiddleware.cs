using System.Text.Json;
using Marmah90.Services.Helper;

namespace Marmah90.WebAPI.Middleware;

// The one error boundary: unexpected failures become one JSON shape. Detail is shown only in Development.
public class ExceptionMiddleware(RequestDelegate next, IHostEnvironment env, ILogger<ExceptionMiddleware> logger)
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);

    public async Task InvokeAsync(HttpContext context)
    {
        try
        {
            await next(context);
        }
        catch (Exception ex)
        {
            if (context.Response.HasStarted) throw;

            var result = ex switch
            {
                ValidationException v => ServiceResult.ValidationError(v.Errors),
                NotFoundException n => ServiceResult.NotFound(n.Message, ErrorCodes.NotFound),
                _ => Unexpected(ex),
            };

            if (result.StatusCode >= 500)
                logger.LogError(ex, "Unhandled exception on {Method} {Path}", context.Request.Method, context.Request.Path);

            context.Response.StatusCode = result.StatusCode;
            context.Response.ContentType = "application/json";
            await context.Response.WriteAsync(JsonSerializer.Serialize(result, JsonOptions));
        }
    }

    private ServiceResult Unexpected(Exception ex)
        => env.IsDevelopment()
            ? ServiceResult.ServerError($"{ex.Message}\n{ex.StackTrace}")
            : ServiceResult.ServerError("Something went wrong. Please try again.");
}
