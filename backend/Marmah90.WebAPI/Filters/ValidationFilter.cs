using FluentValidation;
using Marmah90.Services.Helper;
using Marmah90.WebAPI.Helpers;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.Extensions.Localization;
using Marmah90.Services.Resources;

namespace Marmah90.WebAPI.Filters;

// Runs the FluentValidation validator of every body argument before the action. A bad body never reaches a service.
public class ValidationFilter(IServiceProvider services, IStringLocalizer<SharedResource> localizer) : IAsyncActionFilter
{
    public async Task OnActionExecutionAsync(ActionExecutingContext context, ActionExecutionDelegate next)
    {
        foreach (var argument in context.ActionArguments.Values)
        {
            if (argument is null) continue;

            var validatorType = typeof(IValidator<>).MakeGenericType(argument.GetType());
            if (services.GetService(validatorType) is not IValidator validator) continue;

            var result = await validator.ValidateAsync(new ValidationContext<object>(argument));
            if (result.IsValid) continue;

            var errors = result.Errors
                .GroupBy(e => char.ToLowerInvariant(e.PropertyName[0]) + e.PropertyName[1..])
                .ToDictionary(g => g.Key, g => g.Select(e => e.ErrorMessage).ToArray());
            var failure = ServiceResult.ValidationError(errors, localizer[ErrorCodes.ValidationFailed]);
            context.Result = new ResultActionResult(failure);
            return;
        }

        await next();
    }
}
