using FluentAssertions;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Services;
using StoreSyncBack.Tests.Fixtures;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    public class DashboardServiceTests
    {
        // Segunda-feira, 14/12/2026 15:30
        private static readonly DateTime Agora = new(2026, 12, 14, 15, 30, 0);

        private readonly Mock<IDashboardRepository> _repo = new();
        private readonly Mock<ISaleRepository> _sales = new();
        private readonly Mock<IUserRepository> _users = new();
        private readonly Mock<IEmployeeRepository> _employees = new();
        private readonly Mock<ISettingsService> _settings = new();
        private readonly DashboardService _service;

        public DashboardServiceTests()
        {
            _settings.Setup(s => s.GetAsync()).ReturnsAsync(new StoreSettings { EstoqueLimiteBaixo = 3 });
            _settings.Setup(s => s.GetLimiteBaixoAsync()).ReturnsAsync(3);
            _service = new DashboardService(_repo.Object, _sales.Object, _users.Object, _employees.Object, null, _settings.Object) { Relogio = () => Agora };
            _repo.Setup(r => r.GetSalesTotalsAsync(It.IsAny<DateTime>(), It.IsAny<DateTime>(), It.IsAny<Guid?>())).ReturnsAsync(new DashSalesTotals());
            _repo.Setup(r => r.GetSalesSeriesAsync(It.IsAny<DateTime>(), It.IsAny<DateTime>(), It.IsAny<string>())).ReturnsAsync(Array.Empty<DashPoint>());
            _repo.Setup(r => r.GetSettledSeriesAsync(It.IsAny<DateTime>(), It.IsAny<DateTime>(), It.IsAny<string>())).ReturnsAsync(Array.Empty<DashPoint>());
            _repo.Setup(r => r.GetTopProductsAsync(It.IsAny<DateTime>(), It.IsAny<DateTime>(), It.IsAny<int>())).ReturnsAsync(Array.Empty<DashRanking>());
            _repo.Setup(r => r.GetPaymentShareAsync(It.IsAny<DateTime>(), It.IsAny<DateTime>())).ReturnsAsync(Array.Empty<DashRanking>());
            _repo.Setup(r => r.GetUnitsByCategoryAsync(It.IsAny<DateTime>(), It.IsAny<DateTime>())).ReturnsAsync(Array.Empty<DashRanking>());
            _repo.Setup(r => r.GetRestockAsync(It.IsAny<int>(), It.IsAny<DateTime>(), It.IsAny<DateTime>(), It.IsAny<int>())).ReturnsAsync(Array.Empty<DashRanking>());
            _repo.Setup(r => r.GetStockAsync(It.IsAny<int>())).ReturnsAsync(new DashStock());
            _repo.Setup(r => r.GetSettledAsync(It.IsAny<DateTime>(), It.IsAny<DateTime>())).ReturnsAsync(new DashFinanceTotals());
            _repo.Setup(r => r.GetOpenAsync(It.IsAny<DateTime?>(), It.IsAny<DateTime?>())).ReturnsAsync(new DashOpenTotals());
            _repo.Setup(r => r.GetUpcomingAsync(It.IsAny<DateTime>(), It.IsAny<int>())).ReturnsAsync(Array.Empty<Finance>());
            _sales.Setup(r => r.SearchSalesAsync(It.IsAny<SaleFilter>(), It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(new PaginatedResult<Sale> { Items = new List<Sale>() });
        }

        private static UserAccess Acesso(string perfil = AccessProfiles.Gerente, params (string m, int n)[] p) => new()
        {
            UserId = Guid.NewGuid(), Active = true, ProfileId = perfil, ProfileName = perfil,
            Permissions = AccessModules.Todos.ToDictionary(m => m, m =>
                p.Length == 0 ? AccessLevel.Tudo : p.FirstOrDefault(x => x.m == m).n)
        };

        private static DashboardKpi Kpi(DashboardResult r, string key) => r.Kpis.Single(k => k.Key == key);

        #region Período

        [Fact]
        public void CalcularPeriodo_Hoje_ComparaComOntemAteOMesmoHorario()
        {
            var p = DashboardService.CalcularPeriodo("hoje", Agora);

            p.From.Should().Be(new DateTime(2026, 12, 14));
            p.To.Should().Be(Agora);
            p.PrevFrom.Should().Be(new DateTime(2026, 12, 13));
            p.PrevTo.Should().Be(Agora.AddDays(-1));
            p.Comparacao.Should().Be("vs. ontem");
            p.Granularidade.Should().Be("hour");
        }

        [Fact]
        public void CalcularPeriodo_7Dias_IncluiHojeEComparaCom7DiasAntes()
        {
            var p = DashboardService.CalcularPeriodo("7d", Agora);

            p.From.Should().Be(new DateTime(2026, 12, 8));
            p.PrevFrom.Should().Be(new DateTime(2026, 12, 1));
            p.PrevTo.Should().Be(Agora.AddDays(-7));
            p.Comparacao.Should().Be("vs. 7 dias antes");
        }

        [Fact]
        public void CalcularPeriodo_MesPadrao_ComparaComOMesmoTrechoDoMesAnterior()
        {
            var p = DashboardService.CalcularPeriodo(null, Agora);

            p.Chave.Should().Be("mes");
            p.From.Should().Be(new DateTime(2026, 12, 1));
            p.PrevFrom.Should().Be(new DateTime(2026, 11, 1));
            p.PrevTo.Should().Be(new DateTime(2026, 11, 14, 15, 30, 0));
            p.Comparacao.Should().Be("vs. novembro");
        }

        [Fact]
        public void CalcularPeriodo_Mes31_AnteriorNaoPassaDoFimDoMes()
        {
            var p = DashboardService.CalcularPeriodo("mes", new DateTime(2027, 3, 31, 10, 0, 0));

            p.PrevFrom.Should().Be(new DateTime(2027, 2, 1));
            p.PrevTo.Should().BeOnOrBefore(new DateTime(2027, 3, 1));
            p.Comparacao.Should().Be("vs. fevereiro");
        }

        [Fact]
        public void CalcularPeriodo_Ano_ComparaComOAnoAnterior()
        {
            var p = DashboardService.CalcularPeriodo("ano", Agora);

            p.From.Should().Be(new DateTime(2026, 1, 1));
            p.PrevFrom.Should().Be(new DateTime(2025, 1, 1));
            p.PrevTo.Should().Be(Agora.AddYears(-1));
            p.Comparacao.Should().Be("vs. 2025");
        }

        [Fact]
        public void CalcularPeriodo_Invalido_LancaArgumentExceptionNoCampoPeriodo()
        {
            var act = () => DashboardService.CalcularPeriodo("semana", Agora);

            act.Should().Throw<ArgumentException>().Which.ParamName.Should().Be("periodo");
        }

        [Fact]
        public void Variacao_AnteriorZero_RetornaNull()
        {
            DashboardService.Variacao(100, 0).Should().BeNull();
            DashboardService.Variacao(108.2m, 100).Should().Be(8.2m);
            DashboardService.Variacao(78, 100).Should().Be(-22m);
        }

        #endregion

        #region Abas

        [Fact]
        public async Task GetAbaAsync_AbaInvalida_LancaArgumentExceptionNoCampoAba()
        {
            var ex = await Assert.ThrowsAsync<ArgumentException>(() => _service.GetAbaAsync("clientes", "mes", Acesso()));

            ex.ParamName.Should().Be("aba");
        }

        [Fact]
        public async Task GetAbaAsync_Geral_KpisComVariacaoESaldoPrevisto()
        {
            var p = DashboardService.CalcularPeriodo("mes", Agora);
            _repo.Setup(r => r.GetSalesTotalsAsync(p.From, p.To, null)).ReturnsAsync(new DashSalesTotals { Count = 326, Total = 41885m });
            _repo.Setup(r => r.GetSalesTotalsAsync(p.PrevFrom, p.PrevTo, null)).ReturnsAsync(new DashSalesTotals { Count = 310, Total = 38710m });
            _repo.Setup(r => r.GetOpenAsync(Agora.Date, Agora.Date.AddDays(7)))
                .ReturnsAsync(new DashOpenTotals { Receber = 1000m, Pagar = 2464.55m });

            var r = await _service.GetAbaAsync("geral", "mes", Acesso());

            r.ComparisonLabel.Should().Be("vs. novembro");
            Kpi(r, "faturamento").ValueText.Should().Be("R$ 41.885,00");
            Kpi(r, "faturamento").DeltaPercent.Should().Be(8.2m);
            Kpi(r, "vendas").Value.Should().Be(326);
            Kpi(r, "ticketMedio").Value.Should().Be(Math.Round(41885m / 326, 2));
            var saldo = Kpi(r, "saldoPrevisto7d");
            saldo.Value.Should().Be(-1464.55m);
            saldo.Caption.Should().Be("pagar > receber");
            saldo.Tone.Should().Be("warning");
            r.Chart.Title.Should().Be("Faturamento por semana");
        }

        [Fact]
        public async Task GetAbaAsync_GeralSemFinanceiro_OmiteSaldoPrevisto()
        {
            var acesso = Acesso(AccessProfiles.Vendedor, (AccessModules.Dashboards, 1), (AccessModules.Vendas, 2));

            var r = await _service.GetAbaAsync("geral", "mes", acesso);

            r.Kpis.Should().NotContain(k => k.Key == "saldoPrevisto7d");
            _repo.Verify(r => r.GetOpenAsync(It.IsAny<DateTime?>(), It.IsAny<DateTime?>()), Times.Never);
        }

        [Fact]
        public async Task GetAbaAsync_FinanceiroSemPermissao_Lanca403()
        {
            var acesso = Acesso(AccessProfiles.Vendedor, (AccessModules.Dashboards, 1));

            var ex = await Assert.ThrowsAsync<StoreSyncBack.Errors.BusinessException>(() => _service.GetAbaAsync("financeiro", "mes", acesso));

            ex.Status.Should().Be(403);
            ex.Code.Should().Be("forbidden");
        }

        [Fact]
        public async Task GetAbaAsync_Geral_DestaquesDoPeriodo()
        {
            var p = DashboardService.CalcularPeriodo("mes", Agora);
            _repo.Setup(r => r.GetTopProductsAsync(p.From, p.To, It.IsAny<int>()))
                .ReturnsAsync(new[] { new DashRanking { Nome = "Camiseta básica P", Quantidade = 34, Total = 1696.6m } });
            _repo.Setup(r => r.GetTopEmployeeAsync(p.From, p.To)).ReturnsAsync(new DashRanking { Nome = "Marcos Andrade", Total = 21204.5m });
            _repo.Setup(r => r.GetPaymentShareAsync(p.From, p.To)).ReturnsAsync(new[]
            {
                new DashRanking { Nome = "Pix", Total = 460m }, new DashRanking { Nome = "Dinheiro", Total = 540m }
            });

            var r = await _service.GetAbaAsync("geral", "mes", Acesso());

            r.List.Title.Should().Be("Destaques do período");
            r.List.Items.Select(i => i.Caption).Should().Equal("Mais vendido", "Quem mais vendeu", "Forma mais usada");
            r.List.Items[0].Title.Should().Be("Camiseta básica P");
            r.List.Items[0].ValueText.Should().Be("34 un.");
            r.List.Items[1].ValueText.Should().Be("R$ 21.204,50");
            r.List.Items[2].Title.Should().Be("Dinheiro · 54% do faturamento");
        }

        [Fact]
        public async Task GetAbaAsync_MesPorSemana_BarrasS1AteASemanaAtual()
        {
            var p = DashboardService.CalcularPeriodo("mes", Agora);
            _repo.Setup(r => r.GetSalesSeriesAsync(p.From, p.To, "day")).ReturnsAsync(new[]
            {
                new DashPoint { Quando = new DateTime(2026, 12, 2), Valor = 100 },
                new DashPoint { Quando = new DateTime(2026, 12, 7), Valor = 50 },
                new DashPoint { Quando = new DateTime(2026, 12, 8), Valor = 70 },
                new DashPoint { Quando = new DateTime(2026, 12, 14), Valor = 30 }
            });

            var r = await _service.GetAbaAsync("geral", "mes", Acesso());

            r.Chart.Bars.Select(b => b.Label).Should().Equal("S1", "S2");
            r.Chart.Bars.Select(b => b.Value).Should().Equal(150m, 100m);
        }

        [Fact]
        public async Task GetAbaAsync_Vendas_CancelamentoCaindoEhBomEDiaDaSemana()
        {
            var p = DashboardService.CalcularPeriodo("mes", Agora);
            _repo.Setup(r => r.GetSalesTotalsAsync(p.From, p.To, null)).ReturnsAsync(new DashSalesTotals { Count = 10, Itens = 25, Canceladas = 7, Descontos = 1240m });
            _repo.Setup(r => r.GetSalesTotalsAsync(p.PrevFrom, p.PrevTo, null)).ReturnsAsync(new DashSalesTotals { Count = 8, Canceladas = 9 });
            _repo.Setup(r => r.GetSalesSeriesAsync(p.From, p.To, "day")).ReturnsAsync(new[]
            {
                new DashPoint { Quando = new DateTime(2026, 12, 7), Quantidade = 4 },  // segunda
                new DashPoint { Quando = new DateTime(2026, 12, 14), Quantidade = 3 }, // segunda
                new DashPoint { Quando = new DateTime(2026, 12, 12), Quantidade = 5 }  // sábado
            });

            var r = await _service.GetAbaAsync("vendas", "mes", Acesso());

            Kpi(r, "cancelamentos").GoodWhen.Should().Be("down");
            Kpi(r, "cancelamentos").DeltaPercent.Should().Be(-22.2m);
            Kpi(r, "descontos").ValueText.Should().Be("R$ 1.240,00");
            Kpi(r, "itens").Value.Should().Be(25);
            r.Chart.Unit.Should().Be("count");
            r.Chart.Bars.Select(b => b.Label).Should().Equal("Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom");
            r.Chart.Bars[0].Value.Should().Be(7);
            r.Chart.Bars[5].Value.Should().Be(5);
        }

        [Fact]
        public async Task GetAbaAsync_Estoque_IndicadoresERepor()
        {
            _repo.Setup(r => r.GetStockAsync(3)).ReturnsAsync(new DashStock { Produtos = 128, Categorias = 5, Zerados = 1, Baixos = 3, ValorEmEstoque = 38410m });
            _repo.Setup(r => r.GetRestockAsync(3, It.IsAny<DateTime>(), It.IsAny<DateTime>(), It.IsAny<int>())).ReturnsAsync(new[]
            {
                new DashRanking { Nome = "Calça jeans 42", Estoque = 0, Quantidade = 9 },
                new DashRanking { Nome = "Boné aba curva", Estoque = 2, Quantidade = 15 }
            });

            var r = await _service.GetAbaAsync("estoque", "mes", Acesso());

            Kpi(r, "produtos").Caption.Should().Be("em 5 categorias");
            Kpi(r, "semEstoque").Tone.Should().Be("danger");
            Kpi(r, "estoqueBaixo").Caption.Should().Be("3 un. ou menos");
            Kpi(r, "valorEmEstoque").Caption.Should().Be("a preço de venda");
            r.List.Title.Should().Be("Repor primeiro");
            r.List.Items[0].Caption.Should().Be("0 em estoque · vendeu 9");
            r.List.Items[0].Tag.Should().Be("zerado");
            r.List.Items[1].Tag.Should().Be("baixo");
        }

        [Fact]
        public async Task GetAbaAsync_EstoqueMuitasCategorias_Top5MaisOutras()
        {
            _repo.Setup(r => r.GetUnitsByCategoryAsync(It.IsAny<DateTime>(), It.IsAny<DateTime>()))
                .ReturnsAsync(Enumerable.Range(1, 8).Select(i => new DashRanking { Nome = $"C{i}", Quantidade = 10 - i }));

            var r = await _service.GetAbaAsync("estoque", "mes", Acesso());

            r.Chart.Bars.Select(b => b.Label).Should().Equal("C1", "C2", "C3", "C4", "C5", "Outras");
            r.Chart.Bars[5].Value.Should().Be(4 + 3 + 2);
        }

        [Fact]
        public async Task GetAbaAsync_Financeiro_SaldoAtrasoEProximos()
        {
            var p = DashboardService.CalcularPeriodo("mes", Agora);
            _repo.Setup(r => r.GetSettledAsync(p.From, p.To)).ReturnsAsync(new DashFinanceTotals { Recebido = 39210m, Pago = 24880.4m });
            _repo.Setup(r => r.GetOpenAsync(null, Agora.Date)).ReturnsAsync(new DashOpenTotals { ReceberCount = 1, Receber = 69.9m, PagarCount = 1, Pagar = 500m });
            _repo.Setup(r => r.GetUpcomingAsync(Agora.Date, It.IsAny<int>())).ReturnsAsync(new[]
            {
                new Finance { FinanceId = Guid.NewGuid(), Description = "Energia elétrica", Amount = 312.45m, DueDate = Agora.Date, Type = FinanceType.Pagar },
                new Finance { FinanceId = Guid.NewGuid(), Description = "Aluguel dezembro", Amount = 2400m, DueDate = new DateTime(2026, 12, 15), Type = FinanceType.Pagar }
            });

            var r = await _service.GetAbaAsync("financeiro", "mes", Acesso());

            Kpi(r, "saldo").Value.Should().Be(14329.6m);
            Kpi(r, "emAtraso").Value.Should().Be(569.9m);
            Kpi(r, "emAtraso").Caption.Should().Be("2 títulos");
            Kpi(r, "emAtraso").Tone.Should().Be("danger");
            r.List.Items[0].Caption.Should().Be("Hoje · a pagar");
            r.List.Items[1].Caption.Should().Be("15/12 · a pagar");
            r.List.Items[1].ValueText.Should().Be("R$ 2.400,00");
        }

        [Fact]
        public async Task GetAbaAsync_EstoqueComMinimoProprio_LegendaFalaDoMinimo()
        {
            _repo.Setup(r => r.GetStockAsync(3)).ReturnsAsync(new DashStock { Baixos = 2, ComMinimoProprio = 4 });

            var r = await _service.GetAbaAsync("estoque", "mes", Acesso());

            Kpi(r, "estoqueBaixo").Caption.Should().Be("no mínimo ou abaixo");
        }

        #endregion

        #region Início

        [Fact]
        public async Task GetInicioAsync_MetasDaLojaEDoVendedor()
        {
            var emp = TestData.CreateEmployee();
            emp.DailyGoal = 2000m;
            var user = TestData.CreateUser("marcos");
            user.EmployeeId = emp.EmployeeId;
            _users.Setup(r => r.GetUserByIdAsync(user.UserId)).ReturnsAsync(user);
            _employees.Setup(r => r.GetEmployeeByIdAsync(emp.EmployeeId)).ReturnsAsync(emp);
            _settings.Setup(s => s.GetAsync()).ReturnsAsync(new StoreSettings { MetaDiariaLoja = 5000m, EstoqueLimiteBaixo = 3 });

            var r = await _service.GetInicioAsync(user.UserId, Acesso());

            r.Loja!.Meta.Should().Be(5000m);
            r.Vendedor!.Meta.Should().Be(2000m);
        }

        [Fact]
        public async Task GetInicioAsync_ComFinanceiro_BlocoDaLoja()
        {
            var user = TestData.CreateUser("marcos");
            user.EmployeeId = null;
            _users.Setup(r => r.GetUserByIdAsync(user.UserId)).ReturnsAsync(user);
            _repo.Setup(r => r.GetSalesTotalsAsync(Agora.Date, Agora, null)).ReturnsAsync(new DashSalesTotals { Count = 27, Total = 3482.9m, Itens = 64 });
            _repo.Setup(r => r.GetSalesTotalsAsync(Agora.Date.AddDays(-1), Agora.AddDays(-1), null)).ReturnsAsync(new DashSalesTotals { Total = 3098.6m });
            _repo.Setup(r => r.GetOpenAsync(Agora.Date, Agora.Date.AddDays(1))).ReturnsAsync(new DashOpenTotals { ReceberCount = 3, Receber = 1240m });
            _repo.Setup(r => r.GetOpenAsync(null, Agora.Date)).ReturnsAsync(new DashOpenTotals { PagarCount = 1, Pagar = 380m, MaisAntigo = Agora.Date.AddDays(-2) });

            var r = await _service.GetInicioAsync(user.UserId, Acesso());

            r.Tipo.Should().Be("loja");
            r.Vendedor.Should().BeNull();
            r.Loja!.VendasHoje.Should().Be(3482.9m);
            r.Loja.DeltaPercent.Should().Be(12.4m);
            r.Loja.Meta.Should().BeNull();
            r.Loja.TicketMedio.Should().Be(129m);
            r.Loja.AReceberHojeCount.Should().Be(3);
            r.Loja.APagarVencido.Should().Be(380m);
            r.Loja.APagarVencidoDias.Should().Be(2);
            _sales.Verify(s => s.SearchSalesAsync(It.Is<SaleFilter>(f => f.Sort == "-date"), 5, 0), Times.Once);
        }

        [Fact]
        public async Task GetInicioAsync_Vendedor_SemFinanceiroDaLojaComComissao()
        {
            var emp = TestData.CreateEmployee();
            emp.CommissionRate = 3.5m;
            var user = TestData.CreateUser("julia");
            user.EmployeeId = emp.EmployeeId;
            _users.Setup(r => r.GetUserByIdAsync(user.UserId)).ReturnsAsync(user);
            _employees.Setup(r => r.GetEmployeeByIdAsync(emp.EmployeeId)).ReturnsAsync(emp);
            _repo.Setup(r => r.GetSalesTotalsAsync(Agora.Date, Agora, emp.EmployeeId)).ReturnsAsync(new DashSalesTotals { Count = 9, Total = 1284.4m });
            _repo.Setup(r => r.GetSalesTotalsAsync(new DateTime(2026, 12, 1), Agora, emp.EmployeeId)).ReturnsAsync(new DashSalesTotals { Total = 10060m });
            _repo.Setup(r => r.GetRestockAsync(It.IsAny<int>(), It.IsAny<DateTime>(), It.IsAny<DateTime>(), 3))
                .ReturnsAsync(new[] { new DashRanking { Nome = "Calça jeans 42", Estoque = 0 }, new DashRanking { Nome = "Boné", Estoque = 2 } });
            var acesso = Acesso(AccessProfiles.Vendedor, (AccessModules.Vendas, 2), (AccessModules.Cadastros, 1));

            var r = await _service.GetInicioAsync(user.UserId, acesso);

            r.Tipo.Should().Be("vendedor");
            r.Loja.Should().BeNull();
            r.Vendedor!.VendasHoje.Should().Be(9);
            r.Vendedor.TotalHoje.Should().Be(1284.4m);
            r.Vendedor.ComissaoPrevia.Should().Be(352.10m);
            r.Vendedor.AcabandoNoEstoque.Select(i => i.Caption).Should().Equal("Sem estoque", "2 un.");
            _sales.Verify(s => s.SearchSalesAsync(It.Is<SaleFilter>(f => f.Status == SaleStatus.Aberta && f.EmployeeId == emp.EmployeeId), It.IsAny<int>(), 0), Times.Once);
            _repo.Verify(r => r.GetOpenAsync(It.IsAny<DateTime?>(), It.IsAny<DateTime?>()), Times.Never);
        }

        [Fact]
        public async Task GetInicioAsync_VendedorSemCadastros_NaoMostraEstoque()
        {
            var emp = TestData.CreateEmployee();
            var user = TestData.CreateUser("julia");
            user.EmployeeId = emp.EmployeeId;
            _users.Setup(r => r.GetUserByIdAsync(user.UserId)).ReturnsAsync(user);
            _employees.Setup(r => r.GetEmployeeByIdAsync(emp.EmployeeId)).ReturnsAsync(emp);

            var r = await _service.GetInicioAsync(user.UserId, Acesso(AccessProfiles.Vendedor, (AccessModules.Vendas, 2)));

            r.Vendedor!.AcabandoNoEstoque.Should().BeEmpty();
            _repo.Verify(r => r.GetRestockAsync(It.IsAny<int>(), It.IsAny<DateTime>(), It.IsAny<DateTime>(), It.IsAny<int>()), Times.Never);
        }

        #endregion
    }
}
