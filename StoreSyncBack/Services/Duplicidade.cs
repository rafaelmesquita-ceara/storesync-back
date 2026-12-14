using SharedModels;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    /// <summary>Normalização dos campos únicos e o erro "duplicate" com link para o registro existente.</summary>
    internal static class Duplicidade
    {
        public static string? Texto(string? valor) =>
            string.IsNullOrWhiteSpace(valor) ? null : valor.Trim();

        public static string? Minusculo(string? valor) =>
            Texto(valor)?.ToLowerInvariant();

        public static string? Digitos(string? valor)
        {
            if (string.IsNullOrWhiteSpace(valor)) return null;
            var digitos = new string(valor.Where(char.IsDigit).ToArray());
            return digitos.Length == 0 ? null : digitos;
        }

        /// <summary>Lança 409 "duplicate" se achou outro registro com o mesmo valor.</summary>
        public static void Garantir(DuplicateCheck? encontrado, string campo, string mensagem)
        {
            if (encontrado is not { Exists: true }) return;

            throw new BusinessException("duplicate", mensagem, field: campo)
                .With("conflictId", encontrado.Id)
                .With("conflictName", encontrado.Name)
                .With("conflictReference", encontrado.Reference);
        }

        /// <summary>"Ana Souza · CLI00012" ou só o nome.</summary>
        public static string Descrever(DuplicateCheck encontrado) =>
            string.IsNullOrWhiteSpace(encontrado.Reference) ? encontrado.Name ?? "outro cadastro" : $"{encontrado.Name} · {encontrado.Reference}";
    }
}
