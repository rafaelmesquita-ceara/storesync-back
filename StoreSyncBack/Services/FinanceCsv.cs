using System.Globalization;
using System.Text;
using SharedModels;

namespace StoreSyncBack.Services
{
    /// <summary>
    /// Planilha do financeiro no formato que o Excel brasileiro abre direto:
    /// ";" como separador, vírgula decimal, datas dd/MM/yyyy e UTF-8 com BOM.
    /// </summary>
    public static class FinanceCsv
    {
        private static readonly CultureInfo PtBr = Formatacao.Cultura;

        private const string Cabecalho =
            "Referência;Descrição;Cliente;Tipo;Situação;Título;Vencimento;Valor;Valor liquidado;Liquidado em;Observação";

        public static string Gerar(IEnumerable<Finance> titulos)
        {
            var sb = new StringBuilder();
            sb.Append(Cabecalho).Append("\r\n");

            foreach (var f in titulos)
            {
                sb.AppendJoin(';',
                    Campo(f.Reference),
                    Campo(f.Description),
                    Campo(f.ClientName),
                    f.Type == FinanceType.Receber ? "A receber" : "A pagar",
                    Situacao(f.Status),
                    f.TitleType == FinanceTitleType.Residual ? "Residual" : "Original",
                    f.DueDate.ToString("dd/MM/yyyy", PtBr),
                    Valor(f.Amount),
                    f.SettledAmount.HasValue ? Valor(f.SettledAmount.Value) : string.Empty,
                    f.SettledAt?.ToString("dd/MM/yyyy", PtBr) ?? string.Empty,
                    Campo(f.SettledNote));
                sb.Append("\r\n");
            }

            return sb.ToString();
        }

        public static byte[] Bytes(IEnumerable<Finance> titulos) =>
            new UTF8Encoding(encoderShouldEmitUTF8Identifier: true).GetPreamble()
                .Concat(Encoding.UTF8.GetBytes(Gerar(titulos)))
                .ToArray();

        public static string Situacao(int status) => status switch
        {
            FinanceStatus.Liquidado => "Liquidado",
            FinanceStatus.LiquidadoParcialmente => "Liquidado parcialmente",
            _ => "Aberto"
        };

        private static string Valor(decimal valor) =>
            valor.ToString("0.00", PtBr);

        /// <summary>Aspas quando precisa; texto que começa com = + - @ vira texto (evita fórmula ao abrir).</summary>
        private static string Campo(string? texto)
        {
            if (string.IsNullOrEmpty(texto)) return string.Empty;

            if (texto[0] is '=' or '+' or '-' or '@' or '\t' or '\r')
                texto = "'" + texto;

            var precisaAspas = texto.IndexOfAny(new[] { ';', '"', '\n', '\r' }) >= 0 || texto.StartsWith('\'');
            return precisaAspas ? "\"" + texto.Replace("\"", "\"\"") + "\"" : texto;
        }
    }
}
