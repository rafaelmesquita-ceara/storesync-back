using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;

namespace StoreSyncBack.Errors
{
    /// <summary>
    /// Converte as respostas de erro que os controllers já devolvem (BadRequest("texto"), NotFound(), ...)
    /// em ProblemDetails quando o cliente pede "application/problem+json". Sem esse header, nada muda.
    /// </summary>
    public class ProblemDetailsResultFilter : IAlwaysRunResultFilter
    {
        public void OnResultExecuting(ResultExecutingContext context)
        {
            if (!ApiErrorWriter.WantsProblemDetails(context.HttpContext.Request)) return;

            // O [ApiController] já gera ProblemDetails para NotFound() sem corpo e erros de model binding:
            // só garante o "code" para o app tratar todos os erros do mesmo jeito.
            if (context.Result is ObjectResult { Value: ProblemDetails existing } existingResult)
            {
                var existingStatus = existing.Status ?? existingResult.StatusCode ?? 500;
                existing.Extensions.TryAdd("code", ApiError.CodeForStatus(existingStatus));
                return;
            }

            var (status, value) = context.Result switch
            {
                ObjectResult { StatusCode: >= 400 } obj => (obj.StatusCode!.Value, obj.Value),
                StatusCodeResult { StatusCode: >= 400 } sc => (sc.StatusCode, null),
                _ => (0, (object?)null)
            };
            if (status == 0) return;

            // Validadores devolvem uma lista de mensagens (ex.: login sem senha)
            var messages = value is not string && value is IEnumerable<string> list ? list.ToList() : null;
            var message = value as string ?? (messages is { Count: > 0 } ? string.Join(" ", messages) : null);

            var error = new ApiError(status, ApiError.CodeForStatus(status), message ?? DefaultMessage(status));
            if (messages is { Count: > 0 }) error.With("errors", messages);
            var problem = ApiErrorWriter.ToProblemDetails(error, context.HttpContext.Request.Path);

            var result = new ObjectResult(problem) { StatusCode = status };
            result.ContentTypes.Add(ApiErrorWriter.ProblemJson);
            context.Result = result;
        }

        public void OnResultExecuted(ResultExecutedContext context) { }

        private static string DefaultMessage(int status) => status switch
        {
            400 => "Requisição inválida.",
            401 => "Sessão expirada. Entre novamente.",
            403 => "Você não tem permissão para esta ação.",
            404 => "Registro não encontrado.",
            409 => "Operação não permitida.",
            _ => ApiErrorMapper.InternalMessage
        };
    }
}
