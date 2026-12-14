using FluentAssertions;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Options;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Services;
using StoreSyncBack.Tests.Fixtures;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    /// <summary>Decisões de produto: residual -R1, conta a receber com cliente, metas e estoque mínimo por produto.</summary>
    public class DecisoesProdutoTests
    {
        #region Residual {ref}-R{n}

        private readonly Mock<IFinanceRepository> _fin = new();
        private readonly Mock<IClientRepository> _clients = new();
        private FinanceService Financeiro() => new(_fin.Object, _clients.Object);

        private Finance Titulo(string reference = "NF 8790", int titleType = FinanceTitleType.Original, decimal amount = 2000m,
            int type = FinanceType.Receber, Guid? clientId = null)
        {
            var f = new Finance
            {
                FinanceId = Guid.NewGuid(), Reference = reference, Description = "x", Amount = amount,
                DueDate = new DateTime(2026, 12, 20), Status = FinanceStatus.Aberto, Type = type, TitleType = titleType,
                ClientId = clientId
            };
            _fin.Setup(r => r.GetFinanceByIdAsync(f.FinanceId)).ReturnsAsync(f);
            return f;
        }

        [Fact]
        public async Task PreviewSettleAsync_Original_ResidualR1()
        {
            var f = Titulo();

            var p = await Financeiro().PreviewSettleAsync(f.FinanceId, 1500m);

            p.ReferenciaResidual.Should().Be("NF 8790-R1");
        }

        [Fact]
        public async Task PreviewSettleAsync_ResidualDeResidual_UsaReferenciaDoOriginalER2()
        {
            var original = new Finance { FinanceId = Guid.NewGuid(), Reference = "NF 8790", TitleType = FinanceTitleType.Original };
            var r1 = Titulo("NF 8790-R1", FinanceTitleType.Residual, 500m);
            r1.ParentId = original.FinanceId;
            _fin.Setup(r => r.GetChainAsync(r1.FinanceId)).ReturnsAsync(new[] { original, r1 });

            var p = await Financeiro().PreviewSettleAsync(r1.FinanceId, 200m);

            p.ReferenciaResidual.Should().Be("NF 8790-R2");
        }

        [Fact]
        public async Task PreviewSettleAsync_ReferenciaLonga_CabeEm100Caracteres()
        {
            var f = Titulo(new string('A', 100));

            var p = await Financeiro().PreviewSettleAsync(f.FinanceId, 1500m);

            p.ReferenciaResidual!.Length.Should().BeLessThanOrEqualTo(100);
            p.ReferenciaResidual.Should().EndWith("-R1");
        }

        [Fact]
        public async Task SettleAsync_Parcial_ResidualHerdaOCliente()
        {
            var cliente = Guid.NewGuid();
            var f = Titulo(clientId: cliente);

            await Financeiro().SettleAsync(f.FinanceId, 1500m, null);

            _fin.Verify(r => r.CreateFinanceAsync(It.Is<Finance>(x => x.ClientId == cliente && x.Reference == "NF 8790-R1")), Times.Once);
        }

        #endregion

        #region Conta a receber com cliente

        private static Finance Nova(int type, Guid? clientId) => new()
        {
            FinanceId = Guid.NewGuid(), Reference = "R1", Description = "Crediário", Amount = 100m,
            DueDate = new DateTime(2026, 12, 20), Type = type, ClientId = clientId
        };

        [Fact]
        public async Task CreateFinanceAsync_PagarComCliente_LancaArgumentExceptionNoCampoClientId()
        {
            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                Financeiro().CreateFinanceAsync(Nova(FinanceType.Pagar, Guid.NewGuid())));

            ex.ParamName.Should().Be("clientId");
        }

        [Fact]
        public async Task CreateFinanceAsync_ClienteInexistente_LancaArgumentExceptionNoCampoClientId()
        {
            var id = Guid.NewGuid();
            _clients.Setup(r => r.GetClientByIdAsync(id)).ReturnsAsync((Client?)null);

            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                Financeiro().CreateFinanceAsync(Nova(FinanceType.Receber, id)));

            ex.ParamName.Should().Be("clientId");
        }

        [Fact]
        public async Task CreateFinanceAsync_ReceberComCliente_Grava()
        {
            var cliente = TestData.CreateClient();
            _clients.Setup(r => r.GetClientByIdAsync(cliente.ClientId)).ReturnsAsync(cliente);
            _fin.Setup(r => r.CreateFinanceAsync(It.IsAny<Finance>())).ReturnsAsync(1);

            await Financeiro().CreateFinanceAsync(Nova(FinanceType.Receber, cliente.ClientId));

            _fin.Verify(r => r.CreateFinanceAsync(It.Is<Finance>(x => x.ClientId == cliente.ClientId)), Times.Once);
        }

        [Fact]
        public async Task CreateFinanceAsync_ClienteGuidVazio_GravaSemCliente()
        {
            _fin.Setup(r => r.CreateFinanceAsync(It.IsAny<Finance>())).ReturnsAsync(1);

            await Financeiro().CreateFinanceAsync(Nova(FinanceType.Pagar, Guid.Empty));

            _fin.Verify(r => r.CreateFinanceAsync(It.Is<Finance>(x => x.ClientId == null)), Times.Once);
        }

        [Fact]
        public void FinanceCsv_ComCliente_ColunaCliente()
        {
            var csv = FinanceCsv.Gerar(new[]
            {
                new Finance { Reference = "R1", Description = "Crediário", ClientName = "Ana Souza", Type = FinanceType.Receber,
                    Status = FinanceStatus.Aberto, TitleType = FinanceTitleType.Original, DueDate = new DateTime(2026, 12, 20), Amount = 100m }
            });

            var linhas = csv.Split("\r\n");
            linhas[0].Should().StartWith("Referência;Descrição;Cliente;Tipo;");
            linhas[1].Should().StartWith("R1;Crediário;Ana Souza;A receber;");
        }

        #endregion

        #region Configurações da loja

        private readonly Mock<ISettingsRepository> _settingsRepo = new();

        private SettingsService Configuracoes(int padraoAppsettings = 3) => new(_settingsRepo.Object,
            new MemoryCache(new MemoryCacheOptions()), Options.Create(new EstoqueSettings { LimiteBaixo = padraoAppsettings }));

        [Fact]
        public async Task SettingsGetAsync_SemNadaGravado_UsaPadraoDoAppsettingsESemMeta()
        {
            _settingsRepo.Setup(r => r.GetAllAsync()).ReturnsAsync(new Dictionary<string, string>());

            var s = await Configuracoes(5).GetAsync();

            s.EstoqueLimiteBaixo.Should().Be(5);
            s.MetaDiariaLoja.Should().BeNull();
        }

        [Fact]
        public async Task SettingsGetAsync_Gravado_LeValoresEUsaCache()
        {
            _settingsRepo.Setup(r => r.GetAllAsync()).ReturnsAsync(new Dictionary<string, string>
            {
                ["meta_diaria_loja"] = "5000.00", ["estoque_limite_baixo"] = "4"
            });
            var service = Configuracoes();

            var s = await service.GetAsync();
            await service.GetLimiteBaixoAsync();

            s.MetaDiariaLoja.Should().Be(5000m);
            s.EstoqueLimiteBaixo.Should().Be(4);
            _settingsRepo.Verify(r => r.GetAllAsync(), Times.Once);
        }

        [Fact]
        public async Task SettingsUpdateAsync_Valido_GravaEInvalidaCache()
        {
            _settingsRepo.Setup(r => r.GetAllAsync()).ReturnsAsync(new Dictionary<string, string>());
            var service = Configuracoes();
            await service.GetAsync();

            await service.UpdateAsync(new StoreSettings { MetaDiariaLoja = 4500.5m, EstoqueLimiteBaixo = 2 });
            await service.GetAsync();

            _settingsRepo.Verify(r => r.SetAsync("meta_diaria_loja", "4500.50"), Times.Once);
            _settingsRepo.Verify(r => r.SetAsync("estoque_limite_baixo", "2"), Times.Once);
            _settingsRepo.Verify(r => r.GetAllAsync(), Times.Exactly(2));
        }

        [Fact]
        public async Task SettingsUpdateAsync_SemMeta_ApagaAChave()
        {
            await Configuracoes().UpdateAsync(new StoreSettings { MetaDiariaLoja = null, EstoqueLimiteBaixo = 3 });

            _settingsRepo.Verify(r => r.SetAsync("meta_diaria_loja", null), Times.Once);
        }

        [Theory]
        [InlineData(-1, 3, "metaDiariaLoja")]
        [InlineData(100, -1, "estoqueLimiteBaixo")]
        [InlineData(100, 100001, "estoqueLimiteBaixo")]
        public async Task SettingsUpdateAsync_Invalido_LancaArgumentExceptionNoCampo(double meta, int limite, string campo)
        {
            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                Configuracoes().UpdateAsync(new StoreSettings { MetaDiariaLoja = (decimal)meta, EstoqueLimiteBaixo = limite }));

            ex.ParamName.Should().Be(campo);
        }

        #endregion

        #region Meta do vendedor e estoque mínimo do produto

        [Fact]
        public async Task CreateEmployeeAsync_MetaNegativa_LancaArgumentExceptionNoCampoDailyGoal()
        {
            var func = TestData.CreateEmployee();
            func.DailyGoal = -10m;

            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                new EmployeeService(new Mock<IEmployeeRepository>().Object).CreateEmployeeAsync(func));

            ex.ParamName.Should().Be("dailyGoal");
        }

        [Fact]
        public async Task CreateProductAsync_MinimoNegativo_LancaArgumentExceptionNoCampoMinStock()
        {
            var prod = TestData.CreateProduct();
            prod.MinStock = -1;

            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                new ProductService(new Mock<IProductRepository>().Object).CreateProductAsync(prod));

            ex.ParamName.Should().Be("minStock");
        }

        [Fact]
        public async Task ProductSearch_UsaLimiteDasConfiguracoes()
        {
            var repo = new Mock<IProductRepository>();
            repo.Setup(r => r.SearchProductsAsync(It.IsAny<ProductFilter>(), It.IsAny<int>(), It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(new PaginatedResult<Product> { Items = new List<Product>() });
            var settings = new Mock<ISettingsService>();
            settings.Setup(s => s.GetLimiteBaixoAsync()).ReturnsAsync(7);

            await new ProductService(repo.Object, null, settings.Object).SearchProductsAsync(new ProductFilter { Estoque = "baixo" });

            repo.Verify(r => r.SearchProductsAsync(It.IsAny<ProductFilter>(), 7, It.IsAny<int>(), It.IsAny<int>()), Times.Once);
        }

        #endregion
    }
}
