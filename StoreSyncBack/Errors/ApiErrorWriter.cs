using System.Text.Json;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace StoreSyncBack.Errors
{
    /// <summary>
    /// Escreve erros em dois formatos, conforme o cliente:
    /// - app novo (mobile/web) envia "Accept: application/problem+json" e recebe ProblemDetails com "code";
    /// - desktop atual não envia e continua recebendo a mensagem em texto puro, como sempre.
    /// </summary>
    public static class ApiErrorWriter
    {
        public const string ProblemJson = "application/problem+json";

        private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);

        public static bool WantsProblemDetails(HttpRequest request) =>
            request.Headers.Accept.Any(v => v != null && v.Contains(ProblemJson, StringComparison.OrdinalIgnoreCase));

        public static ProblemDetails ToProblemDetails(ApiError error, string? instance = null)
        {
            var problem = new ProblemDetails
            {
                Status = error.Status,
                Title = TitleFor(error.Status),
                Detail = error.Message,
                Instance = instance
            };
            problem.Extensions["code"] = error.Code;
            if (error.Field != null) problem.Extensions["field"] = error.Field;
            foreach (var (key, value) in error.Extensions) problem.Extensions[key] = value;
            return problem;
        }

        public static async Task WriteAsync(HttpContext context, ApiError error, CancellationToken ct = default)
        {
            context.Response.StatusCode = error.Status;

            if (WantsProblemDetails(context.Request))
            {
                context.Response.ContentType = ProblemJson;
                var problem = ToProblemDetails(error, context.Request.Path);
                await JsonSerializer.SerializeAsync(context.Response.Body, problem, JsonOptions, ct);
                return;
            }

            context.Response.ContentType = "text/plain; charset=utf-8";
            await context.Response.WriteAsync(error.Message, ct);
        }

        private static string TitleFor(int status) => status switch
        {
            400 => "Dados inválidos",
            401 => "Não autenticado",
            403 => "Sem permissão",
            404 => "Não encontrado",
            409 => "Operação não permitida",
            _ when status >= 500 => "Erro interno",
            _ => "Erro"
        };
    }
}
