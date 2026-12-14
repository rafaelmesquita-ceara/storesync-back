using Npgsql;

namespace StoreSyncBack.Errors
{
    /// <summary>Erro de API já traduzido: status HTTP, código estável e mensagem para o usuário.</summary>
    public class ApiError
    {
        public int Status { get; }
        public string Code { get; }
        public string Message { get; }
        public string? Field { get; }
        public Dictionary<string, object?> Extensions { get; } = new();

        public ApiError(int status, string code, string message, string? field = null)
        {
            Status = status;
            Code = code;
            Message = message;
            Field = field;
        }

        public ApiError With(string key, object? value)
        {
            Extensions[key] = value;
            return this;
        }

        public static string CodeForStatus(int status) => status switch
        {
            400 => "validation",
            401 => "unauthorized",
            403 => "forbidden",
            404 => "not_found",
            409 => "business_rule",
            _ when status >= 500 => "internal_error",
            _ => "error"
        };
    }

    public static class ApiErrorMapper
    {
        public const string InternalMessage = "Erro interno.";

        public static ApiError Map(Exception ex)
        {
            switch (ex)
            {
                case BusinessException be:
                    var error = new ApiError(be.Status, be.Code, be.Message, be.Field);
                    foreach (var (key, value) in be.Extensions) error.With(key, value);
                    return error;

                case PostgresException { SqlState: PostgresErrorCodes.UniqueViolation } pg:
                    return new ApiError(409, "duplicate", "Já existe um registro com esses dados.")
                        .With("constraint", pg.ConstraintName);

                case PostgresException { SqlState: PostgresErrorCodes.ForeignKeyViolation } pg:
                    return new ApiError(409, "in_use", "O registro está vinculado a outros dados e não pode ser alterado ou excluído.")
                        .With("constraint", pg.ConstraintName);

                case KeyNotFoundException:
                    return new ApiError(404, "not_found", ex.Message);

                case ArgumentException arg:
                    // ArgumentException acrescenta " (Parameter 'x')" à Message (texto pode vir localizado); usa só o original
                    var message = arg.ParamName != null
                        ? System.Text.RegularExpressions.Regex.Replace(
                            arg.Message, $@"\s*\([^()]*'{System.Text.RegularExpressions.Regex.Escape(arg.ParamName)}'\)$", "")
                        : arg.Message;
                    return new ApiError(400, "validation", message, arg.ParamName);

                case InvalidOperationException:
                    return new ApiError(409, "business_rule", ex.Message);

                default:
                    return new ApiError(500, "internal_error", InternalMessage);
            }
        }
    }
}
