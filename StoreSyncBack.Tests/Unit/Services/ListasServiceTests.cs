using FluentAssertions;
using Microsoft.Extensions.Options;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Services;
using StoreSyncBack.Tests.Fixtures;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    /// <summary>Busca, filtros e ordenação das listas (etapa 3 do mobile).</summary>
    public class ListasServiceTests
    {
        private static PaginatedResult<T> Vazio<T>() => new() { Items = new List<T>() };

        #region Vendas

        private readonly Mock<ISaleRepository> _saleRepo = new();

        private SaleService CriarSaleService() =>
            new(_saleRepo.Object, new Mock<ISalePaymentRepository>().Object,
                new Mock<ICaixaRepository>().Object, new Mock<IClientRepository>().Object);

        [Fact]
        public async Task SearchSalesAsync_FiltroValido_RepassaFiltroEPaginacao()
        {
            var filtro = new SaleFilter { Status = SaleStatus.Finalizada, From = new DateTime(2026, 12, 1), To = new DateTime(2026, 12, 14) };
            _saleRepo.Setup(r => r.SearchSalesAsync(filtro, 20, 40)).ReturnsAsync(Vazio<Sale>());

            await CriarSaleService().SearchSalesAsync(filtro, 20, 40);

            _saleRepo.Verify(r => r.SearchSalesAsync(filtro, 20, 40), Times.Once);
        }

        [Theory]
        [InlineData("   ", null)]
        [InlineData("", null)]
        [InlineData("  1028 ", "1028")]
        public async Task SearchSalesAsync_BuscaComEspacos_ApadaEVaziaViraNull(string busca, string? esperado)
        {
            _saleRepo.Setup(r => r.SearchSalesAsync(It.IsAny<SaleFilter>(), It.IsAny<int>(), It.IsAny<int>())).ReturnsAsync(Vazio<Sale>());

            await CriarSaleService().SearchSalesAsync(new SaleFilter { Search = busca });

            _saleRepo.Verify(r => r.SearchSalesAsync(It.Is<SaleFilter>(f => f.Search == esperado), 50, 0), Times.Once);
        }

        [Fact]
        public async Task SearchSalesAsync_PeriodoInvertido_LancaArgumentExceptionNoCampoFrom()
        {
            var filtro = new SaleFilter { From = new DateTime(2026, 12, 10), To = new DateTime(2026, 12, 1) };

            var act = () => CriarSaleService().SearchSalesAsync(filtro);

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("from");
        }

        [Fact]
        public async Task SearchSalesAsync_StatusInvalido_LancaArgumentExceptionNoCampoStatus()
        {
            var act = () => CriarSaleService().SearchSalesAsync(new SaleFilter { Status = 9 });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("status");
        }

        [Fact]
        public async Task SearchSalesAsync_SortInvalido_LancaArgumentExceptionNoCampoSort()
        {
            var act = () => CriarSaleService().SearchSalesAsync(new SaleFilter { Sort = "drop table" });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("sort");
        }

        [Fact]
        public async Task SearchSalesAsync_SortEmMaiusculas_NormalizaParaMinusculas()
        {
            _saleRepo.Setup(r => r.SearchSalesAsync(It.IsAny<SaleFilter>(), It.IsAny<int>(), It.IsAny<int>())).ReturnsAsync(Vazio<Sale>());

            await CriarSaleService().SearchSalesAsync(new SaleFilter { Sort = " -Total " });

            _saleRepo.Verify(r => r.SearchSalesAsync(It.Is<SaleFilter>(f => f.Sort == "-total"), 50, 0), Times.Once);
        }

        [Fact]
        public async Task GetSalesSummaryAsync_FiltroValido_RetornaResumoDoRepositorio()
        {
            var resumo = new SaleSummary { Count = 3, Total = 300m, TicketMedio = 100m, Canceladas = 1 };
            _saleRepo.Setup(r => r.GetSalesSummaryAsync(It.IsAny<SaleFilter>())).ReturnsAsync(resumo);

            var result = await CriarSaleService().GetSalesSummaryAsync(new SaleFilter());

            result.Should().BeSameAs(resumo);
        }

        [Fact]
        public async Task GetSalesSummaryAsync_PeriodoInvertido_LancaArgumentException()
        {
            var act = () => CriarSaleService().GetSalesSummaryAsync(new SaleFilter { From = new DateTime(2026, 12, 2), To = new DateTime(2026, 12, 1) });

            await act.Should().ThrowAsync<ArgumentException>();
        }

        #endregion

        #region Financeiro

        private readonly Mock<IFinanceRepository> _financeRepo = new();
        private FinanceService CriarFinanceService() => new(_financeRepo.Object);

        [Fact]
        public async Task SearchFinanceAsync_TipoInvalido_LancaArgumentExceptionNoCampoType()
        {
            var act = () => CriarFinanceService().SearchFinanceAsync(new FinanceFilter { Type = 7 });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("type");
        }

        [Fact]
        public async Task SearchFinanceAsync_StatusInvalido_LancaArgumentExceptionNoCampoStatus()
        {
            var act = () => CriarFinanceService().SearchFinanceAsync(new FinanceFilter { Status = new List<int> { FinanceStatus.Aberto, 8 } });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("status");
        }

        [Fact]
        public async Task SearchFinanceAsync_PrazoInvalido_LancaArgumentExceptionNoCampoPrazo()
        {
            var act = () => CriarFinanceService().SearchFinanceAsync(new FinanceFilter { Prazo = "ontem" });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("prazo");
        }

        [Fact]
        public async Task SearchFinanceAsync_PrazoValido_RepassaPrazoNormalizadoEDataDeHoje()
        {
            _financeRepo.Setup(r => r.SearchFinanceAsync(It.IsAny<FinanceFilter>(), It.IsAny<DateTime>(), It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(Vazio<Finance>());

            await CriarFinanceService().SearchFinanceAsync(new FinanceFilter { Prazo = "Vencidos", Type = FinanceType.Pagar });

            _financeRepo.Verify(r => r.SearchFinanceAsync(
                It.Is<FinanceFilter>(f => f.Prazo == FinancePrazo.Vencidos && f.Type == FinanceType.Pagar),
                BrazilDateTime.Now.Date, 50, 0), Times.Once);
        }

        [Fact]
        public async Task SearchFinanceAsync_PeriodoInvertido_LancaArgumentException()
        {
            var act = () => CriarFinanceService().SearchFinanceAsync(new FinanceFilter { From = new DateTime(2026, 12, 9), To = new DateTime(2026, 12, 1) });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("from");
        }

        [Fact]
        public async Task GetFinanceSummaryAsync_TipoValido_UsaDataDeHoje()
        {
            var resumo = new FinanceSummary();
            _financeRepo.Setup(r => r.GetFinanceSummaryAsync(FinanceType.Receber, BrazilDateTime.Now.Date)).ReturnsAsync(resumo);

            var result = await CriarFinanceService().GetFinanceSummaryAsync(FinanceType.Receber);

            result.Should().BeSameAs(resumo);
        }

        [Fact]
        public async Task GetFinanceSummaryAsync_TipoInvalido_LancaArgumentException()
        {
            var act = () => CriarFinanceService().GetFinanceSummaryAsync(3);

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("type");
        }

        #endregion

        #region Produtos

        private readonly Mock<IProductRepository> _productRepo = new();

        [Fact]
        public async Task SearchProductsAsync_EstoqueInvalido_LancaArgumentExceptionNoCampoEstoque()
        {
            var act = () => new ProductService(_productRepo.Object).SearchProductsAsync(new ProductFilter { Estoque = "muito" });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("estoque");
        }

        [Fact]
        public async Task SearchProductsAsync_SemConfiguracao_UsaLimiteBaixoPadrao3()
        {
            _productRepo.Setup(r => r.SearchProductsAsync(It.IsAny<ProductFilter>(), It.IsAny<int>(), It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(Vazio<Product>());

            await new ProductService(_productRepo.Object).SearchProductsAsync(new ProductFilter { Estoque = "BAIXO" });

            _productRepo.Verify(r => r.SearchProductsAsync(It.Is<ProductFilter>(f => f.Estoque == EstoqueFiltro.Baixo), 3, 50, 0), Times.Once);
        }

        [Fact]
        public async Task SearchProductsAsync_LimiteConfigurado_UsaLimiteDaConfiguracao()
        {
            _productRepo.Setup(r => r.SearchProductsAsync(It.IsAny<ProductFilter>(), It.IsAny<int>(), It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(Vazio<Product>());
            var service = new ProductService(_productRepo.Object, Options.Create(new EstoqueSettings { LimiteBaixo = 5 }));

            await service.SearchProductsAsync(new ProductFilter());

            _productRepo.Verify(r => r.SearchProductsAsync(It.IsAny<ProductFilter>(), 5, 50, 0), Times.Once);
        }

        [Fact]
        public async Task SearchProductsAsync_SortInvalido_LancaArgumentException()
        {
            var act = () => new ProductService(_productRepo.Object).SearchProductsAsync(new ProductFilter { Sort = "custo" });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("sort");
        }

        [Fact]
        public async Task GetProductSummaryAsync_Chamado_PreencheLimiteBaixo()
        {
            _productRepo.Setup(r => r.GetProductSummaryAsync(It.IsAny<ProductFilter>(), 3))
                .ReturnsAsync(new ProductSummary { Total = 10, Baixo = 2, Zerado = 1 });

            var result = await new ProductService(_productRepo.Object).GetProductSummaryAsync(new ProductFilter());

            result.Baixo.Should().Be(2);
            result.LimiteBaixo.Should().Be(3);
        }

        #endregion

        #region Clientes, funcionários, categorias, comissões, caixa

        [Fact]
        public async Task SearchClientsAsync_StatusInvalido_LancaArgumentExceptionNoCampoStatus()
        {
            var act = () => new ClientService(new Mock<IClientRepository>().Object).SearchClientsAsync(new ClientFilter { Status = 0 });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("status");
        }

        [Fact]
        public async Task SearchClientsAsync_BuscaComEspacos_RepassaAparada()
        {
            var repo = new Mock<IClientRepository>();
            repo.Setup(r => r.SearchClientsAsync(It.IsAny<ClientFilter>(), It.IsAny<int>(), It.IsAny<int>())).ReturnsAsync(Vazio<Client>());

            await new ClientService(repo.Object).SearchClientsAsync(new ClientFilter { Search = "  ana ", Status = ClientStatus.Ativo });

            repo.Verify(r => r.SearchClientsAsync(It.Is<ClientFilter>(f => f.Search == "ana" && f.Status == ClientStatus.Ativo), 50, 0), Times.Once);
        }

        [Fact]
        public async Task SearchEmployeesAsync_SemUsuario_RepassaFiltro()
        {
            var repo = new Mock<IEmployeeRepository>();
            repo.Setup(r => r.SearchEmployeesAsync(It.IsAny<EmployeeFilter>(), It.IsAny<int>(), It.IsAny<int>())).ReturnsAsync(Vazio<Employee>());

            await new EmployeeService(repo.Object).SearchEmployeesAsync(new EmployeeFilter { SemUsuario = true });

            repo.Verify(r => r.SearchEmployeesAsync(It.Is<EmployeeFilter>(f => f.SemUsuario == true && f.Search == null), 50, 0), Times.Once);
        }

        [Fact]
        public async Task SearchCategoriesAsync_Busca_RepassaAparada()
        {
            var repo = new Mock<ICategoryRepository>();
            repo.Setup(r => r.SearchCategoriesAsync(It.IsAny<CategoryFilter>(), It.IsAny<int>(), It.IsAny<int>())).ReturnsAsync(Vazio<Category>());

            await new CategoryService(repo.Object).SearchCategoriesAsync(new CategoryFilter { Search = " vest " });

            repo.Verify(r => r.SearchCategoriesAsync(It.Is<CategoryFilter>(f => f.Search == "vest"), 50, 0), Times.Once);
        }

        [Fact]
        public async Task SearchCommissionsAsync_PeriodoInvertido_LancaArgumentException()
        {
            var service = new CommissionService(new Mock<ICommissionRepository>().Object, new Mock<ISaleRepository>().Object, new Mock<IEmployeeRepository>().Object);

            var act = () => service.SearchCommissionsAsync(new CommissionFilter { From = new DateTime(2026, 12, 2), To = new DateTime(2026, 11, 1) });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("from");
        }

        [Fact]
        public async Task SearchCaixaAsync_StatusInvalido_LancaArgumentException()
        {
            var service = new CaixaService(new Mock<ICaixaRepository>().Object, new Mock<CaixaPdfReportService>().Object);

            var act = () => service.SearchAsync(new CaixaFilter { Status = 5 });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("status");
        }

        [Fact]
        public async Task GetCaixaListSummaryAsync_FiltroValido_RetornaResumoDoRepositorio()
        {
            var repo = new Mock<ICaixaRepository>();
            var resumo = new CaixaListSummary { Count = 13, TotalVendas = 41885m, Diferencas = -7.5m };
            repo.Setup(r => r.GetListSummaryAsync(It.IsAny<CaixaFilter>())).ReturnsAsync(resumo);
            var service = new CaixaService(repo.Object, new Mock<CaixaPdfReportService>().Object);

            var result = await service.GetListSummaryAsync(new CaixaFilter { ComDiferenca = true });

            result.Should().BeSameAs(resumo);
        }

        #endregion

        #region Busca global

        private readonly Mock<IClientRepository> _clientRepo = new();

        private GlobalSearchService CriarBusca()
        {
            _productRepo.Setup(r => r.SearchProductsAsync(It.IsAny<ProductFilter>(), It.IsAny<int>(), It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(new PaginatedResult<Product> { Items = new List<Product> { TestData.CreateProduct() } });
            _clientRepo.Setup(r => r.SearchClientsAsync(It.IsAny<ClientFilter>(), It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(new PaginatedResult<Client> { Items = new List<Client> { TestData.CreateClient() } });
            _saleRepo.Setup(r => r.SearchSalesAsync(It.IsAny<SaleFilter>(), It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(new PaginatedResult<Sale> { Items = new List<Sale> { TestData.CreateSale() } });
            return new GlobalSearchService(_productRepo.Object, _clientRepo.Object, _saleRepo.Object);
        }

        [Theory]
        [InlineData(null)]
        [InlineData("")]
        [InlineData(" a ")]
        public async Task GlobalSearch_TermoCurto_RetornaVazioSemConsultar(string? q)
        {
            var result = await CriarBusca().SearchAsync(q, null);

            result.Products.Should().BeEmpty();
            result.Clients.Should().BeEmpty();
            result.Sales.Should().BeEmpty();
            _productRepo.Verify(r => r.SearchProductsAsync(It.IsAny<ProductFilter>(), It.IsAny<int>(), It.IsAny<int>(), It.IsAny<int>()), Times.Never);
        }

        [Fact]
        public async Task GlobalSearch_PerfilSemVendas_NaoBuscaVendas()
        {
            var permitidos = new[] { GlobalSearchTypes.Products, GlobalSearchTypes.Clients };

            var result = await CriarBusca().SearchAsync("camisa", null, 5, permitidos);

            result.Sales.Should().BeEmpty();
            result.Products.Should().HaveCount(1);
            _saleRepo.Verify(r => r.SearchSalesAsync(It.IsAny<SaleFilter>(), It.IsAny<int>(), It.IsAny<int>()), Times.Never);
        }

        [Fact]
        public async Task GlobalSearch_TipoPedidoSemPermissao_FicaVazio()
        {
            var result = await CriarBusca().SearchAsync("camisa", "sales", 5, new[] { GlobalSearchTypes.Products });

            result.Sales.Should().BeEmpty();
            result.Products.Should().BeEmpty();
            _saleRepo.Verify(r => r.SearchSalesAsync(It.IsAny<SaleFilter>(), It.IsAny<int>(), It.IsAny<int>()), Times.Never);
        }

        [Fact]
        public async Task GlobalSearch_SemTipos_BuscaNosTresComLimitePadrao5()
        {
            var result = await CriarBusca().SearchAsync(" camisa ", null);

            result.Query.Should().Be("camisa");
            result.Products.Should().HaveCount(1);
            result.Clients.Should().HaveCount(1);
            result.Sales.Should().HaveCount(1);
            _productRepo.Verify(r => r.SearchProductsAsync(It.Is<ProductFilter>(f => f.Search == "camisa"), It.IsAny<int>(), 5, 0), Times.Once);
            _clientRepo.Verify(r => r.SearchClientsAsync(It.Is<ClientFilter>(f => f.Search == "camisa"), 5, 0), Times.Once);
            _saleRepo.Verify(r => r.SearchSalesAsync(It.Is<SaleFilter>(f => f.Search == "camisa"), 5, 0), Times.Once);
        }

        [Fact]
        public async Task GlobalSearch_SoProdutos_NaoConsultaClientesNemVendas()
        {
            var result = await CriarBusca().SearchAsync("camisa", "Products");

            result.Products.Should().HaveCount(1);
            result.Clients.Should().BeEmpty();
            _clientRepo.Verify(r => r.SearchClientsAsync(It.IsAny<ClientFilter>(), It.IsAny<int>(), It.IsAny<int>()), Times.Never);
            _saleRepo.Verify(r => r.SearchSalesAsync(It.IsAny<SaleFilter>(), It.IsAny<int>(), It.IsAny<int>()), Times.Never);
        }

        [Fact]
        public async Task GlobalSearch_TipoDesconhecido_LancaArgumentExceptionNoCampoTypes()
        {
            var act = () => CriarBusca().SearchAsync("camisa", "products,pedidos");

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("types");
        }

        [Theory]
        [InlineData(0, 5)]
        [InlineData(-3, 5)]
        [InlineData(50, 20)]
        [InlineData(8, 8)]
        public async Task GlobalSearch_Limite_AplicaPadraoETeto(int pedido, int aplicado)
        {
            await CriarBusca().SearchAsync("camisa", "clients", pedido);

            _clientRepo.Verify(r => r.SearchClientsAsync(It.IsAny<ClientFilter>(), aplicado, 0), Times.Once);
        }

        #endregion
    }
}
