using Microsoft.AspNetCore.Diagnostics;

namespace StoreSyncBack.Errors
{
    /// <summary>Trata toda exceção que chega ao pipeline e responde com o status e a mensagem corretos.</summary>
    public class ApiExceptionHandler : IExceptionHandler
    {
        private readonly ILogger<ApiExceptionHandler> _logger;

        public ApiExceptionHandler(ILogger<ApiExceptionHandler> logger)
        {
            _logger = logger;
        }

        public async ValueTask<bool> TryHandleAsync(HttpContext httpContext, Exception exception, CancellationToken cancellationToken)
        {
            var error = ApiErrorMapper.Map(exception);

            if (error.Status >= 500)
                _logger.LogError(exception, "Erro não tratado em {Method} {Path}", httpContext.Request.Method, httpContext.Request.Path);
            else
                _logger.LogWarning("{Code} em {Method} {Path}: {Message}", error.Code, httpContext.Request.Method, httpContext.Request.Path, exception.Message);

            await ApiErrorWriter.WriteAsync(httpContext, error, cancellationToken);
            return true;
        }
    }
}
