namespace StoreSyncBack.Services
{
    /// <summary>Normalização e validação dos filtros das listas. Erro → ArgumentException com o campo (400 + field).</summary>
    internal static class FiltroValidacao
    {
        /// <summary>Busca aparada; vazia ou só espaços vira null.</summary>
        public static string? Busca(string? termo) =>
            string.IsNullOrWhiteSpace(termo) ? null : termo.Trim();

        public static void Periodo(DateTime? from, DateTime? to)
        {
            if (from.HasValue && to.HasValue && from.Value.Date > to.Value.Date)
                throw new ArgumentException("A data inicial não pode ser depois da final.", "from");
        }

        /// <summary>Valor de uma lista fechada (sort, prazo, estoque...). Devolve em minúsculas; vazio vira null.</summary>
        public static string? Opcao(string? valor, IReadOnlyCollection<string> permitidos, string campo)
        {
            if (string.IsNullOrWhiteSpace(valor)) return null;

            var normalizado = valor.Trim().ToLowerInvariant();
            if (!permitidos.Contains(normalizado))
                throw new ArgumentException($"Valor inválido. Use: {string.Join(", ", permitidos)}.", campo);
            return normalizado;
        }

        public static void Status(int? valor, string campo, params int[] permitidos)
        {
            if (valor.HasValue && !permitidos.Contains(valor.Value))
                throw new ArgumentException($"Valor inválido. Use: {string.Join(", ", permitidos)}.", campo);
        }
    }
}
