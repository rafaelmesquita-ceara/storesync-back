using System.Globalization;

namespace StoreSyncBack.Services
{
    /// <summary>Formatação pt-BR para mensagens ao usuário, independente da cultura do servidor (o container roda em invariante).</summary>
    public static class Formatacao
    {
        private static readonly CultureInfo PtBr = new("pt-BR");

        public static CultureInfo Cultura => PtBr;

        /// <summary>R$ 1.234,56</summary>
        public static string Reais(decimal valor) => "R$ " + valor.ToString("N2", PtBr);
    }
}
