using System.Text;
using Dapper;

namespace StoreSyncBack.Repositories
{
    /// <summary>
    /// Monta o WHERE das listas com parâmetros (nunca concatena valor do usuário no SQL).
    /// Busca textual usa ss_norm() (migration 012): sem diferenciar maiúsculas nem acentos.
    /// </summary>
    internal sealed class SqlFiltro
    {
        private readonly List<string> _condicoes = new();

        public DynamicParameters Params { get; } = new();

        public SqlFiltro E(string condicao)
        {
            _condicoes.Add(condicao);
            return this;
        }

        public SqlFiltro E(string condicao, string nome, object? valor)
        {
            Params.Add(nome, valor);
            return E(condicao);
        }

        /// <summary>
        /// Busca em várias colunas (OR). Termo sem letras (CPF, telefone com máscara) também compara só os dígitos, se tiver 3+.
        /// </summary>
        public SqlFiltro Busca(string? termo, string[] colunasTexto, string[]? colunasDigitos = null)
        {
            if (string.IsNullOrWhiteSpace(termo)) return this;

            Params.Add("Busca", Like(termo));
            var partes = colunasTexto.Select(c => $"ss_norm({c}) LIKE ss_norm(@Busca)").ToList();

            var digitos = new string(termo.Where(char.IsDigit).ToArray());
            if (colunasDigitos != null && digitos.Length >= 3 && !termo.Any(char.IsLetter))
            {
                Params.Add("BuscaDigitos", "%" + digitos + "%");
                partes.AddRange(colunasDigitos.Select(c => $"regexp_replace(COALESCE({c}, ''), '\\D', '', 'g') LIKE @BuscaDigitos"));
            }

            return E("(" + string.Join(" OR ", partes) + ")");
        }

        /// <summary>Dia inteiro: coluna >= From e coluna &lt; To + 1 dia.</summary>
        public SqlFiltro Periodo(string coluna, DateTime? from, DateTime? to)
        {
            if (from.HasValue) E($"{coluna} >= @PeriodoDe", "PeriodoDe", from.Value.Date);
            if (to.HasValue) E($"{coluna} < @PeriodoAte", "PeriodoAte", to.Value.Date.AddDays(1));
            return this;
        }

        public string Where => _condicoes.Count == 0 ? string.Empty : "WHERE " + string.Join(" AND ", _condicoes);

        public string And => _condicoes.Count == 0 ? string.Empty : " AND " + string.Join(" AND ", _condicoes);

        /// <summary>%termo% com %, _ e \ tratados como texto.</summary>
        public static string Like(string termo)
        {
            var sb = new StringBuilder("%");
            foreach (var ch in termo.Trim())
            {
                if (ch is '%' or '_' or '\\') sb.Append('\\');
                sb.Append(ch);
            }
            return sb.Append('%').ToString();
        }

        /// <summary>Cláusula ORDER BY a partir de um mapa fechado (o valor já foi validado no service).</summary>
        public static string OrderBy(string? sort, IReadOnlyDictionary<string, string> mapa, string padrao) =>
            sort != null && mapa.TryGetValue(sort, out var clausula) ? clausula : padrao;
    }
}
