using Microsoft.Extensions.Options;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    /// <summary>Intervalo do período e o anterior equivalente, ambos [From, To).</summary>
    public record PeriodoDash(string Chave, DateTime From, DateTime To, DateTime PrevFrom, DateTime PrevTo,
        string Comparacao, string Granularidade);

    /// <summary>
    /// Início (por perfil) e as 4 abas de Dashboards. O período atual vai até agora e é comparado com o
    /// mesmo trecho do período anterior (hoje até 15h30 × ontem até 15h30; 1º a 14 de dezembro × 1º a 14 de novembro).
    /// </summary>
    public class DashboardService : IDashboardService
    {
        private const int TamanhoLista = 3;

        private static readonly string[] DiasDaSemana = { "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom" };
        private static readonly string[] Meses = { "Jan", "Fev", "Mar", "Abr", "Mai", "Jun", "Jul", "Ago", "Set", "Out", "Nov", "Dez" };

        private readonly IDashboardRepository _repo;
        private readonly ISaleRepository _sales;
        private readonly IUserRepository _users;
        private readonly IEmployeeRepository _employees;
        private readonly int _limitePadrao;
        private readonly ISettingsService? _settings;

        /// <summary>Hora atual (America/Sao_Paulo); substituível nos testes.</summary>
        public Func<DateTime> Relogio { get; set; } = () => BrazilDateTime.Now;

        public DashboardService(IDashboardRepository repo, ISaleRepository sales, IUserRepository users,
            IEmployeeRepository employees, IOptions<EstoqueSettings>? estoque = null, ISettingsService? settings = null)
        {
            _repo = repo;
            _sales = sales;
            _users = users;
            _employees = employees;
            _limitePadrao = Math.Max(0, estoque?.Value?.LimiteBaixo ?? 3);
            _settings = settings;
        }

        private async Task<StoreSettings> ConfiguracoesAsync() =>
            _settings == null ? new StoreSettings { EstoqueLimiteBaixo = _limitePadrao } : await _settings.GetAsync();

        #region Período e variação

        public static PeriodoDash CalcularPeriodo(string? periodo, DateTime agora)
        {
            var chave = FiltroValidacao.Opcao(periodo, DashboardPeriodos.Todos, "periodo") ?? DashboardPeriodos.Mes;
            var hoje = agora.Date;

            switch (chave)
            {
                case DashboardPeriodos.Hoje:
                    return new PeriodoDash(chave, hoje, agora, hoje.AddDays(-1), agora.AddDays(-1), "vs. ontem", "hour");

                case DashboardPeriodos.Dias7:
                    var ini7 = hoje.AddDays(-6);
                    return new PeriodoDash(chave, ini7, agora, ini7.AddDays(-7), agora.AddDays(-7), "vs. 7 dias antes", "day");

                case DashboardPeriodos.Ano:
                    var iniAno = new DateTime(agora.Year, 1, 1);
                    return new PeriodoDash(chave, iniAno, agora, iniAno.AddYears(-1), agora.AddYears(-1),
                        $"vs. {agora.Year - 1}", "day");

                default:
                    var iniMes = new DateTime(agora.Year, agora.Month, 1);
                    var prevFrom = iniMes.AddMonths(-1);
                    // AddMonths ajusta 31/03 → 28/02; nunca invade o mês atual.
                    var prevTo = agora.AddMonths(-1);
                    if (prevTo > iniMes) prevTo = iniMes;
                    var nomeMes = Formatacao.Cultura.DateTimeFormat.GetMonthName(prevFrom.Month);
                    return new PeriodoDash(DashboardPeriodos.Mes, iniMes, agora, prevFrom, prevTo, $"vs. {nomeMes}", "day");
            }
        }

        /// <summary>Variação % com 1 casa; nula se o anterior é zero.</summary>
        public static decimal? Variacao(decimal atual, decimal anterior) =>
            anterior == 0 ? null : Math.Round((atual - anterior) / anterior * 100m, 1, MidpointRounding.AwayFromZero);

        private static decimal Ticket(DashSalesTotals t) => t.Count == 0 ? 0 : Math.Round(t.Total / t.Count, 2);

        private static string Contagem(decimal n) => n.ToString("N0", Formatacao.Cultura);

        private static DashboardKpi Comparado(string key, string label, decimal atual, decimal anterior, bool dinheiro,
            string goodWhen = "up") => new()
        {
            Key = key,
            Label = label,
            Value = atual,
            ValueText = dinheiro ? Formatacao.Reais(atual) : Contagem(atual),
            Previous = anterior,
            DeltaPercent = Variacao(atual, anterior),
            GoodWhen = goodWhen
        };

        private static DashboardKpi Simples(string key, string label, decimal valor, bool dinheiro, string? caption, string? tone = null) => new()
        {
            Key = key,
            Label = label,
            Value = valor,
            ValueText = dinheiro ? Formatacao.Reais(valor) : Contagem(valor),
            Caption = caption,
            Tone = tone
        };

        private static string Titulos(int n) => n == 1 ? "1 título" : $"{n} títulos";

        #endregion

        #region Abas

        public async Task<DashboardResult> GetAbaAsync(string? aba, string? periodo, UserAccess acesso)
        {
            var chave = FiltroValidacao.Opcao(aba, DashboardAbas.Todas, "aba") ?? DashboardAbas.Geral;
            var p = CalcularPeriodo(periodo, Relogio());
            var veFinanceiro = acesso.Nivel(AccessModules.Financeiro) >= AccessLevel.Ver;

            if (chave == DashboardAbas.Financeiro && !veFinanceiro)
                throw new BusinessException("forbidden",
                        $"Seu perfil ({acesso.ProfileName}) não tem acesso a Financeiro.", 403)
                    .With("module", AccessModules.Financeiro);

            var result = new DashboardResult
            {
                Aba = chave, Periodo = p.Chave, From = p.From, To = p.To,
                PreviousFrom = p.PrevFrom, PreviousTo = p.PrevTo, ComparisonLabel = p.Comparacao
            };

            // Sequencial: os repositórios compartilham a mesma conexão (scoped).
            switch (chave)
            {
                case DashboardAbas.Vendas: await MontarVendasAsync(result, p); break;
                case DashboardAbas.Estoque: await MontarEstoqueAsync(result, p); break;
                case DashboardAbas.Financeiro: await MontarFinanceiroAsync(result, p); break;
                default: await MontarGeralAsync(result, p, veFinanceiro); break;
            }
            return result;
        }

        private async Task MontarGeralAsync(DashboardResult r, PeriodoDash p, bool veFinanceiro)
        {
            var atual = await _repo.GetSalesTotalsAsync(p.From, p.To);
            var anterior = await _repo.GetSalesTotalsAsync(p.PrevFrom, p.PrevTo);

            r.Kpis.Add(Comparado("faturamento", "Faturamento", atual.Total, anterior.Total, true));
            r.Kpis.Add(Comparado("vendas", "Vendas", atual.Count, anterior.Count, false));
            r.Kpis.Add(Comparado("ticketMedio", "Ticket médio", Ticket(atual), Ticket(anterior), true));

            if (veFinanceiro)
            {
                var hoje = Relogio().Date;
                var semana = await _repo.GetOpenAsync(hoje, hoje.AddDays(7));
                var saldo = semana.Receber - semana.Pagar;
                r.Kpis.Add(Simples("saldoPrevisto7d", "Saldo previsto 7 dias", saldo, true,
                    saldo < 0 ? "pagar > receber" : "receber ≥ pagar", saldo < 0 ? "warning" : null));
            }

            var serie = await _repo.GetSalesSeriesAsync(p.From, p.To, p.Granularidade);
            r.Chart = new DashboardChart
            {
                Title = $"Faturamento {TituloAgrupamento(p)}", Unit = "money",
                Bars = Agrupar(p, serie.Select(s => (s.Quando, s.Valor)))
            };

            r.List.Title = "Destaques do período";
            var top = (await _repo.GetTopProductsAsync(p.From, p.To, 1)).FirstOrDefault();
            if (top != null)
                r.List.Items.Add(new DashboardListItem
                {
                    Caption = "Mais vendido", Title = top.Nome, Id = top.Id,
                    Value = top.Quantidade, ValueText = $"{Contagem(top.Quantidade)} un."
                });

            var vendedor = await _repo.GetTopEmployeeAsync(p.From, p.To);
            if (vendedor != null)
                r.List.Items.Add(new DashboardListItem
                {
                    Caption = "Quem mais vendeu", Title = vendedor.Nome, Id = vendedor.Id,
                    Value = vendedor.Total, ValueText = Formatacao.Reais(vendedor.Total)
                });

            var formas = (await _repo.GetPaymentShareAsync(p.From, p.To)).ToList();
            var totalFormas = formas.Sum(f => f.Total);
            var forma = formas.OrderByDescending(f => f.Total).FirstOrDefault();
            if (forma != null && totalFormas > 0)
            {
                var pct = Math.Round(forma.Total / totalFormas * 100m, 0, MidpointRounding.AwayFromZero);
                r.List.Items.Add(new DashboardListItem
                {
                    Caption = "Forma mais usada", Title = $"{forma.Nome} · {pct:0}% do faturamento", Value = pct
                });
            }
        }

        private async Task MontarVendasAsync(DashboardResult r, PeriodoDash p)
        {
            var atual = await _repo.GetSalesTotalsAsync(p.From, p.To);
            var anterior = await _repo.GetSalesTotalsAsync(p.PrevFrom, p.PrevTo);

            r.Kpis.Add(Comparado("vendas", "Vendas", atual.Count, anterior.Count, false));
            r.Kpis.Add(Comparado("itens", "Itens vendidos", atual.Itens, anterior.Itens, false));
            r.Kpis.Add(Comparado("cancelamentos", "Cancelamentos", atual.Canceladas, anterior.Canceladas, false, "down"));
            r.Kpis.Add(Comparado("descontos", "Descontos dados", atual.Descontos, anterior.Descontos, true, "down"));

            // Por dia da semana (segunda a domingo), quantidade de vendas.
            var serie = await _repo.GetSalesSeriesAsync(p.From, p.To, p.Granularidade == "hour" ? "hour" : "day");
            var porDia = new decimal[7];
            foreach (var s in serie)
                porDia[((int)s.Quando.DayOfWeek + 6) % 7] += s.Quantidade;
            r.Chart = new DashboardChart
            {
                Title = "Vendas por dia da semana", Unit = "count", Note = "quantidade",
                Bars = DiasDaSemana.Select((d, i) => new DashboardBar { Label = d, Value = porDia[i] }).ToList()
            };

            r.List.Title = "Produtos mais vendidos";
            foreach (var prod in await _repo.GetTopProductsAsync(p.From, p.To, TamanhoLista))
                r.List.Items.Add(new DashboardListItem
                {
                    Caption = $"{Contagem(prod.Quantidade)} un.", Title = prod.Nome, Id = prod.Id,
                    Value = prod.Total, ValueText = Formatacao.Reais(prod.Total)
                });
        }

        private async Task MontarEstoqueAsync(DashboardResult r, PeriodoDash p)
        {
            var limite = (await ConfiguracoesAsync()).EstoqueLimiteBaixo;
            var e = await _repo.GetStockAsync(limite);

            r.Kpis.Add(Simples("produtos", "Produtos ativos", e.Produtos, false,
                e.Categorias == 1 ? "em 1 categoria" : $"em {e.Categorias} categorias"));
            r.Kpis.Add(Simples("semEstoque", "Sem estoque", e.Zerados, false, "não pode vender", e.Zerados > 0 ? "danger" : null));
            r.Kpis.Add(Simples("estoqueBaixo", "Estoque baixo", e.Baixos, false,
                e.ComMinimoProprio > 0 ? "no mínimo ou abaixo" : $"{limite} un. ou menos", e.Baixos > 0 ? "warning" : null));
            r.Kpis.Add(Simples("valorEmEstoque", "Valor em estoque", e.ValorEmEstoque, true, "a preço de venda"));

            r.Chart = new DashboardChart
            {
                Title = "Unidades vendidas por categoria", Unit = "count", Note = "no período",
                Bars = TopComOutras((await _repo.GetUnitsByCategoryAsync(p.From, p.To))
                    .Select(c => new DashboardBar { Label = c.Nome, Value = c.Quantidade }))
            };

            r.List.Title = "Repor primeiro";
            r.List.Items.AddRange((await _repo.GetRestockAsync(limite, p.From, p.To, TamanhoLista)).Select(Repor));
        }

        private const int MaxBarras = 5;

        /// <summary>As maiores barras; o restante somado em "Outras".</summary>
        private static List<DashboardBar> TopComOutras(IEnumerable<DashboardBar> barras)
        {
            var ordenadas = barras.OrderByDescending(b => b.Value).ToList();
            if (ordenadas.Count <= MaxBarras + 1) return ordenadas;
            var top = ordenadas.Take(MaxBarras).ToList();
            top.Add(new DashboardBar { Label = "Outras", Value = ordenadas.Skip(MaxBarras).Sum(b => b.Value) });
            return top;
        }

        private static DashboardListItem Repor(DashRanking x) => new()
        {
            Id = x.Id,
            Title = x.Nome,
            Caption = $"{Contagem(x.Estoque)} em estoque · vendeu {Contagem(x.Quantidade)}",
            Value = x.Estoque,
            ValueText = x.Estoque <= 0 ? "Zerado" : "Baixo",
            Tag = x.Estoque <= 0 ? "zerado" : "baixo"
        };

        private async Task MontarFinanceiroAsync(DashboardResult r, PeriodoDash p)
        {
            var atual = await _repo.GetSettledAsync(p.From, p.To);
            var anterior = await _repo.GetSettledAsync(p.PrevFrom, p.PrevTo);
            var hoje = Relogio().Date;
            var atraso = await _repo.GetOpenAsync(null, hoje);

            r.Kpis.Add(Comparado("recebido", "Recebido", atual.Recebido, anterior.Recebido, true));
            r.Kpis.Add(Comparado("pago", "Pago", atual.Pago, anterior.Pago, true, "down"));
            var emAtraso = atraso.Receber + atraso.Pagar;
            var qtd = atraso.ReceberCount + atraso.PagarCount;
            r.Kpis.Add(Simples("emAtraso", "Em atraso", emAtraso, true, Titulos(qtd), qtd > 0 ? "danger" : null));
            r.Kpis.Add(Comparado("saldo", "Saldo do período", atual.Recebido - atual.Pago, anterior.Recebido - anterior.Pago, true));

            // A liquidação guarda só a data: "hoje" vira uma barra única.
            var serie = (await _repo.GetSettledSeriesAsync(p.From, p.To, "day")).ToList();
            r.Chart = p.Chave == DashboardPeriodos.Hoje
                ? new DashboardChart
                {
                    Title = "Saldo de hoje", Unit = "money", Note = "recebido − pago",
                    Bars = new() { new DashboardBar { Label = "Hoje", Value = serie.Sum(s => s.Valor) } }
                }
                : new DashboardChart
                {
                    Title = $"Saldo {TituloAgrupamento(p)}", Unit = "money", Note = "recebido − pago",
                    Bars = Agrupar(p, serie.Select(s => (s.Quando, s.Valor)))
                };

            r.List.Title = "Próximos vencimentos";
            foreach (var f in await _repo.GetUpcomingAsync(hoje, TamanhoLista))
            {
                var quando = f.DueDate.Date == hoje ? "Hoje" : f.DueDate.ToString("dd/MM", Formatacao.Cultura);
                r.List.Items.Add(new DashboardListItem
                {
                    Id = f.FinanceId,
                    Caption = $"{quando} · {(f.Type == FinanceType.Receber ? "a receber" : "a pagar")}",
                    Title = string.IsNullOrWhiteSpace(f.Description) ? f.Reference ?? "" : f.Description,
                    Value = f.Amount,
                    ValueText = Formatacao.Reais(f.Amount)
                });
            }
        }

        private static string TituloAgrupamento(PeriodoDash p) => p.Chave switch
        {
            DashboardPeriodos.Hoje => "por hora",
            DashboardPeriodos.Dias7 => "por dia",
            DashboardPeriodos.Ano => "por mês",
            _ => "por semana"
        };

        /// <summary>
        /// Barras do gráfico: hoje por hora (da primeira hora com movimento até agora), 7 dias por dia,
        /// mês por semana (S1 = dias 1–7 …) e ano por mês, sempre até o período atual.
        /// </summary>
        public static List<DashboardBar> Agrupar(PeriodoDash p, IEnumerable<(DateTime Quando, decimal Valor)> pontos)
        {
            var lista = pontos.ToList();
            switch (p.Chave)
            {
                case DashboardPeriodos.Hoje:
                    if (lista.Count == 0) return new();
                    var primeira = lista.Min(x => x.Quando.Hour);
                    return Enumerable.Range(primeira, p.To.Hour - primeira + 1)
                        .Select(h => new DashboardBar { Label = $"{h}h", Value = lista.Where(x => x.Quando.Hour == h).Sum(x => x.Valor) })
                        .ToList();

                case DashboardPeriodos.Dias7:
                    return Enumerable.Range(0, 7).Select(i => p.From.AddDays(i))
                        .Select(d => new DashboardBar
                        {
                            Label = DiasDaSemana[((int)d.DayOfWeek + 6) % 7],
                            Value = lista.Where(x => x.Quando.Date == d).Sum(x => x.Valor)
                        }).ToList();

                case DashboardPeriodos.Ano:
                    return Enumerable.Range(1, p.To.Month)
                        .Select(m => new DashboardBar { Label = Meses[m - 1], Value = lista.Where(x => x.Quando.Month == m).Sum(x => x.Valor) })
                        .ToList();

                default:
                    var semanas = (p.To.Day - 1) / 7 + 1;
                    return Enumerable.Range(1, semanas)
                        .Select(s => new DashboardBar { Label = $"S{s}", Value = lista.Where(x => (x.Quando.Day - 1) / 7 + 1 == s).Sum(x => x.Valor) })
                        .ToList();
            }
        }

        #endregion

        #region Início

        public async Task<InicioResult> GetInicioAsync(Guid userId, UserAccess acesso)
        {
            var agora = Relogio();
            var hoje = agora.Date;
            var result = new InicioResult();
            var user = await _users.GetUserByIdAsync(userId);
            var config = await ConfiguracoesAsync();

            // Valores sensíveis da loja só para quem vê o financeiro (design: "Sem permissão").
            if (acesso.Nivel(AccessModules.Financeiro) >= AccessLevel.Ver && acesso.Nivel(AccessModules.Vendas) >= AccessLevel.Ver)
            {
                result.Tipo = "loja";
                var hojeT = await _repo.GetSalesTotalsAsync(hoje, agora);
                var ontem = await _repo.GetSalesTotalsAsync(hoje.AddDays(-1), agora.AddDays(-1));
                var receberHoje = await _repo.GetOpenAsync(hoje, hoje.AddDays(1));
                var vencidos = await _repo.GetOpenAsync(null, hoje);
                var ultimas = await _sales.SearchSalesAsync(new SaleFilter { Sort = "-date" }, 5, 0);

                result.Loja = new InicioLoja
                {
                    VendasHoje = hojeT.Total,
                    Meta = config.MetaDiariaLoja,
                    VendasOntemMesmoHorario = ontem.Total,
                    DeltaPercent = Variacao(hojeT.Total, ontem.Total),
                    Vendas = hojeT.Count,
                    TicketMedio = Ticket(hojeT),
                    Itens = hojeT.Itens,
                    AReceberHoje = receberHoje.Receber,
                    AReceberHojeCount = receberHoje.ReceberCount,
                    APagarVencido = vencidos.Pagar,
                    APagarVencidoCount = vencidos.PagarCount,
                    APagarVencidoDias = vencidos.PagarCount > 0 && vencidos.MaisAntigo.HasValue
                        ? (hoje - vencidos.MaisAntigo.Value.Date).Days : null,
                    UltimasVendas = ultimas.Items.ToList()
                };
            }

            if (user?.EmployeeId is { } employeeId)
            {
                var emp = await _employees.GetEmployeeByIdAsync(employeeId);
                if (emp != null)
                {
                    var meuHoje = await _repo.GetSalesTotalsAsync(hoje, agora, employeeId);
                    var meuMes = await _repo.GetSalesTotalsAsync(new DateTime(hoje.Year, hoje.Month, 1), agora, employeeId);
                    var abertas = await _sales.SearchSalesAsync(
                        new SaleFilter { Status = SaleStatus.Aberta, EmployeeId = employeeId, Sort = "-date" }, 5, 0);

                    var vendedor = new InicioVendedor
                    {
                        EmployeeId = employeeId,
                        Nome = emp.Name,
                        VendasHoje = meuHoje.Count,
                        TotalHoje = meuHoje.Total,
                        Meta = emp.DailyGoal,
                        VendasMes = meuMes.Total,
                        ComissaoTaxa = emp.CommissionRate,
                        ComissaoPrevia = Math.Round(meuMes.Total * emp.CommissionRate / 100m, 2, MidpointRounding.AwayFromZero),
                        VendasAbertas = abertas.Items.ToList()
                    };

                    if (acesso.Nivel(AccessModules.Cadastros) >= AccessLevel.Ver)
                        vendedor.AcabandoNoEstoque = (await _repo.GetRestockAsync(config.EstoqueLimiteBaixo, hoje.AddDays(-30), agora, TamanhoLista))
                            .Select(x => new DashboardListItem
                            {
                                Id = x.Id, Title = x.Nome, Value = x.Estoque,
                                Caption = x.Estoque <= 0 ? "Sem estoque" : $"{Contagem(x.Estoque)} un.",
                                Tag = x.Estoque <= 0 ? "zerado" : "baixo"
                            }).ToList();

                    result.Vendedor = vendedor;
                }
            }

            return result;
        }

        #endregion
    }
}
