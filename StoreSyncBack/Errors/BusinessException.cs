namespace StoreSyncBack.Errors
{
    /// <summary>
    /// Regra de negócio violada, com um código estável que o app usa para decidir o que mostrar
    /// (ex.: "category_in_use"). Herda de InvalidOperationException para continuar compatível com
    /// os controllers que já tratam esse tipo.
    /// </summary>
    public class BusinessException : InvalidOperationException
    {
        public string Code { get; }
        public int Status { get; }
        public string? Field { get; }
        public Dictionary<string, object?> Extensions { get; } = new();

        public BusinessException(string code, string message, int status = 409, string? field = null)
            : base(message)
        {
            Code = code;
            Status = status;
            Field = field;
        }

        public BusinessException With(string key, object? value)
        {
            Extensions[key] = value;
            return this;
        }
    }
}
