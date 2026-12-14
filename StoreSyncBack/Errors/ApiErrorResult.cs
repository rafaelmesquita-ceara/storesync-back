using Microsoft.AspNetCore.Mvc;

namespace StoreSyncBack.Errors
{
    /// <summary>Resultado de erro que respeita o formato do cliente (ProblemDetails ou texto puro).</summary>
    public class ApiErrorResult : IActionResult
    {
        public ApiError Error { get; }

        public ApiErrorResult(ApiError error) => Error = error;

        public Task ExecuteResultAsync(ActionContext context) =>
            ApiErrorWriter.WriteAsync(context.HttpContext, Error, context.HttpContext.RequestAborted);
    }
}
