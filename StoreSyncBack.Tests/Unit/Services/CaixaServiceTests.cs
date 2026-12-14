using FluentAssertions;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Services;
using StoreSyncBack.Tests.Fixtures;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    public class CaixaServiceTests
    {
        private readonly Mock<ICaixaRepository> _repoMock;
        private readonly Mock<CaixaPdfReportService> _pdfMock;
        private readonly CaixaService _service;

        public CaixaServiceTests()
        {
            _repoMock = new Mock<ICaixaRepository>();
            _pdfMock = new Mock<CaixaPdfReportService>();
            _service = new CaixaService(_repoMock.Object, _pdfMock.Object);
        }

        #region AbrirCaixaAsync

        [Fact]
        public async Task AbrirCaixaAsync_QuandoNenhumCaixaAberto_CriaCaixaComSucesso()
        {
            _repoMock.Setup(r => r.GetCaixaAbertoAsync()).ReturnsAsync((Caixa?)null);
            _repoMock.Setup(r => r.CreateAsync(It.IsAny<Caixa>())).ReturnsAsync(Guid.NewGuid());

            var result = await _service.AbrirCaixaAsync(100m);

            result.Should().NotBeNull();
            result.ValorAbertura.Should().Be(100m);
            result.Status.Should().Be(CaixaStatus.Aberto);
            _repoMock.Verify(r => r.CreateAsync(It.IsAny<Caixa>()), Times.Once);
        }

        [Fact]
        public async Task AbrirCaixaAsync_QuandoCaixaJaAberto_LancaInvalidOperationException()
        {
            var caixaAberto = TestData.CreateCaixa(status: CaixaStatus.Aberto);
            _repoMock.Setup(r => r.GetCaixaAbertoAsync()).ReturnsAsync(caixaAberto);

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _service.AbrirCaixaAsync(100m));
        }

        #endregion

        #region FecharCaixaAsync

        [Fact]
        public async Task FecharCaixaAsync_QuandoCaixaNaoEncontrado_LancaArgumentException()
        {
            _repoMock.Setup(r => r.GetByIdAsync(It.IsAny<Guid>())).ReturnsAsync((Caixa?)null);

            await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.FecharCaixaAsync(Guid.NewGuid(), 100m));
        }

        [Fact]
        public async Task FecharCaixaAsync_QuandoCaixaFechado_LancaInvalidOperationException()
        {
            var caixa = TestData.CreateCaixa(status: CaixaStatus.Fechado);
            _repoMock.Setup(r => r.GetByIdAsync(caixa.CaixaId)).ReturnsAsync(caixa);

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _service.FecharCaixaAsync(caixa.CaixaId, 100m));
        }

        [Fact]
        public async Task FecharCaixaAsync_QuandoValorFechamentoMenorQueEsperado_CalculaFaltante()
        {
            var caixa = TestData.CreateCaixa(status: CaixaStatus.Aberto, valorAbertura: 100m);
            var vendas = new List<Sale> { TestData.CreateSale(totalAmount: 50m, status: SaleStatus.Finalizada) };

            _repoMock.Setup(r => r.GetByIdAsync(caixa.CaixaId)).ReturnsAsync(caixa);
            _repoMock.Setup(r => r.GetVendasByCaixaAsync(caixa.CaixaId)).ReturnsAsync(vendas);
            _repoMock.Setup(r => r.GetTotalDinheiroLiquidoByCaixaAsync(caixa.CaixaId)).ReturnsAsync(50m);
            _repoMock.Setup(r => r.GetMovimentacoesByCaixaAsync(caixa.CaixaId)).ReturnsAsync(new List<MovimentacaoCaixa>());
            _repoMock.Setup(r => r.FecharAsync(It.IsAny<Guid>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal?>(), It.IsAny<decimal?>(), It.IsAny<string?>())).ReturnsAsync(1);

            // saldoEsperado = 100 + 50 = 150; valorFechamento = 145; diferenca = -5 → faltante
            await _service.FecharCaixaAsync(caixa.CaixaId, 145m);

            _repoMock.Verify(r => r.FecharAsync(
                caixa.CaixaId,
                145m,
                50m,
                0m,
                0m,
                5m,   // valorFaltante
                null  // valorSobra
                , null // observacao
            ), Times.Once);
        }

        [Fact]
        public async Task FecharCaixaAsync_QuandoValorFechamentoMaiorQueEsperado_CalculaSobra()
        {
            var caixa = TestData.CreateCaixa(status: CaixaStatus.Aberto, valorAbertura: 100m);
            var vendas = new List<Sale> { TestData.CreateSale(totalAmount: 50m, status: SaleStatus.Finalizada) };

            _repoMock.Setup(r => r.GetByIdAsync(caixa.CaixaId)).ReturnsAsync(caixa);
            _repoMock.Setup(r => r.GetVendasByCaixaAsync(caixa.CaixaId)).ReturnsAsync(vendas);
            _repoMock.Setup(r => r.GetTotalDinheiroLiquidoByCaixaAsync(caixa.CaixaId)).ReturnsAsync(50m);
            _repoMock.Setup(r => r.GetMovimentacoesByCaixaAsync(caixa.CaixaId)).ReturnsAsync(new List<MovimentacaoCaixa>());
            _repoMock.Setup(r => r.FecharAsync(It.IsAny<Guid>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal?>(), It.IsAny<decimal?>(), It.IsAny<string?>())).ReturnsAsync(1);

            // saldoEsperado = 100 + 50 = 150; valorFechamento = 160; diferenca = +10 → sobra
            await _service.FecharCaixaAsync(caixa.CaixaId, 160m);

            _repoMock.Verify(r => r.FecharAsync(
                caixa.CaixaId,
                160m,
                50m,
                0m,
                0m,
                null, // valorFaltante
                10m   // valorSobra
                , null // observacao
            ), Times.Once);
        }

        [Fact]
        public async Task FecharCaixaAsync_ComSangriaESuprimento_CalculaCorretamente()
        {
            var caixa = TestData.CreateCaixa(status: CaixaStatus.Aberto, valorAbertura: 200m);
            var vendas = new List<Sale> { TestData.CreateSale(totalAmount: 100m, status: SaleStatus.Finalizada) };
            var movimentacoes = new List<MovimentacaoCaixa>
            {
                TestData.CreateMovimentacao(tipo: MovimentacaoTipo.Sangria, valor: 30m),
                TestData.CreateMovimentacao(tipo: MovimentacaoTipo.Suprimento, valor: 20m)
            };

            _repoMock.Setup(r => r.GetByIdAsync(caixa.CaixaId)).ReturnsAsync(caixa);
            _repoMock.Setup(r => r.GetVendasByCaixaAsync(caixa.CaixaId)).ReturnsAsync(vendas);
            _repoMock.Setup(r => r.GetTotalDinheiroLiquidoByCaixaAsync(caixa.CaixaId)).ReturnsAsync(100m);
            _repoMock.Setup(r => r.GetMovimentacoesByCaixaAsync(caixa.CaixaId)).ReturnsAsync(movimentacoes);
            _repoMock.Setup(r => r.FecharAsync(It.IsAny<Guid>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal?>(), It.IsAny<decimal?>(), It.IsAny<string?>())).ReturnsAsync(1);

            // saldoEsperado = 200 + 100 + 20 - 30 = 290; valorFechamento = 290 → sem faltante/sobra
            await _service.FecharCaixaAsync(caixa.CaixaId, 290m);

            _repoMock.Verify(r => r.FecharAsync(
                caixa.CaixaId,
                290m,
                100m,
                30m,
                20m,
                null, // valorFaltante
                null  // valorSobra
                , null // observacao
            ), Times.Once);
        }

        [Fact]
        public async Task FecharCaixaAsync_ComVendasEmPixECartao_SomaApenasDinheiroNoEsperado()
        {
            var caixa = TestData.CreateCaixa(status: CaixaStatus.Aberto, valorAbertura: 100m);
            var vendas = new List<Sale>
            {
                TestData.CreateSale(totalAmount: 80m, status: SaleStatus.Finalizada),  // pago em Pix
                TestData.CreateSale(totalAmount: 70m, status: SaleStatus.Finalizada),  // pago em dinheiro
                TestData.CreateSale(totalAmount: 999m, status: SaleStatus.Cancelada)
            };

            _repoMock.Setup(r => r.GetByIdAsync(caixa.CaixaId)).ReturnsAsync(caixa);
            _repoMock.Setup(r => r.GetVendasByCaixaAsync(caixa.CaixaId)).ReturnsAsync(vendas);
            // R$ 100 recebidos em dinheiro com R$ 30 de troco => R$ 70 líquidos na gaveta
            _repoMock.Setup(r => r.GetTotalDinheiroLiquidoByCaixaAsync(caixa.CaixaId)).ReturnsAsync(70m);
            _repoMock.Setup(r => r.GetMovimentacoesByCaixaAsync(caixa.CaixaId)).ReturnsAsync(new List<MovimentacaoCaixa>());
            _repoMock.Setup(r => r.FecharAsync(It.IsAny<Guid>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal?>(), It.IsAny<decimal?>(), It.IsAny<string?>())).ReturnsAsync(1);

            // saldoEsperado = 100 + 70 = 170 (Pix e cartão não entram na gaveta)
            await _service.FecharCaixaAsync(caixa.CaixaId, 170m);

            _repoMock.Verify(r => r.FecharAsync(
                caixa.CaixaId,
                170m,
                150m,  // total de vendas finalizadas, todas as formas (informativo)
                0m,
                0m,
                null,
                null
                , null // observacao
            ), Times.Once);
        }

        #endregion

        #region GetByIdAsync / GetCaixaAbertoAsync

        [Fact]
        public async Task GetByIdAsync_CaixaExistente_PreencheDinheiroLiquidoESaldoEsperado()
        {
            var caixa = TestData.CreateCaixa(status: CaixaStatus.Aberto, valorAbertura: 100m);
            caixa.TotalSuprimentos = 20m;
            caixa.TotalSangrias = 30m;
            _repoMock.Setup(r => r.GetByIdAsync(caixa.CaixaId)).ReturnsAsync(caixa);
            _repoMock.Setup(r => r.GetTotalDinheiroLiquidoByCaixaAsync(caixa.CaixaId)).ReturnsAsync(70m);
            _repoMock.Setup(r => r.GetMovimentacoesByCaixaAsync(caixa.CaixaId)).ReturnsAsync(new List<MovimentacaoCaixa>
            {
                TestData.CreateMovimentacao(MovimentacaoTipo.Suprimento, 20m),
                TestData.CreateMovimentacao(MovimentacaoTipo.Sangria, 30m)
            });

            var result = await _service.GetByIdAsync(caixa.CaixaId);

            result!.TotalDinheiroLiquido.Should().Be(70m);
            // 100 + 70 + 20 - 30
            result.SaldoEsperado.Should().Be(160m);
        }

        [Fact]
        public async Task GetCaixaAbertoAsync_CaixaAberto_CalculaSaldoEsperadoComMovimentacoesAtuais()
        {
            // enquanto o caixa está aberto, total_sangrias/total_suprimentos da tabela ainda estão zerados
            var caixa = TestData.CreateCaixa(status: CaixaStatus.Aberto, valorAbertura: 50m);
            _repoMock.Setup(r => r.GetCaixaAbertoAsync()).ReturnsAsync(caixa);
            _repoMock.Setup(r => r.GetTotalDinheiroLiquidoByCaixaAsync(caixa.CaixaId)).ReturnsAsync(40m);
            _repoMock.Setup(r => r.GetMovimentacoesByCaixaAsync(caixa.CaixaId)).ReturnsAsync(new List<MovimentacaoCaixa>
            {
                TestData.CreateMovimentacao(MovimentacaoTipo.Sangria, 25m)
            });

            var result = await _service.GetCaixaAbertoAsync();

            result!.SaldoEsperado.Should().Be(65m);
        }

        #endregion

        #region AddMovimentacaoAsync

        [Fact]
        public async Task AddMovimentacaoAsync_QuandoCaixaFechado_LancaInvalidOperationException()
        {
            _repoMock.Setup(r => r.GetCaixaAbertoAsync()).ReturnsAsync((Caixa?)null);

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _service.AddMovimentacaoAsync(Guid.NewGuid(), MovimentacaoTipo.Sangria, "Teste", 50m));
        }

        [Fact]
        public async Task AddMovimentacaoAsync_QuandoValorZero_LancaArgumentException()
        {
            var caixa = TestData.CreateCaixa(status: CaixaStatus.Aberto);
            _repoMock.Setup(r => r.GetCaixaAbertoAsync()).ReturnsAsync(caixa);

            await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.AddMovimentacaoAsync(caixa.CaixaId, MovimentacaoTipo.Sangria, "Teste", 0m));
        }

        [Fact]
        public async Task AddMovimentacaoAsync_QuandoDadosValidos_AdicionaMovimentacao()
        {
            var caixa = TestData.CreateCaixa(status: CaixaStatus.Aberto, valorAbertura: 100m);
            _repoMock.Setup(r => r.GetCaixaAbertoAsync()).ReturnsAsync(caixa);
            _repoMock.Setup(r => r.AddMovimentacaoAsync(It.IsAny<MovimentacaoCaixa>())).ReturnsAsync(1);

            await _service.AddMovimentacaoAsync(caixa.CaixaId, MovimentacaoTipo.Sangria, "Retirada", 50m);

            _repoMock.Verify(r => r.AddMovimentacaoAsync(It.Is<MovimentacaoCaixa>(m =>
                m.CaixaId == caixa.CaixaId &&
                m.Tipo == MovimentacaoTipo.Sangria &&
                m.Valor == 50m)), Times.Once);
        }

        private Caixa ArrangeGaveta(decimal abertura, decimal dinheiroLiquido, params MovimentacaoCaixa[] movimentacoes)
        {
            var caixa = TestData.CreateCaixa(status: CaixaStatus.Aberto, valorAbertura: abertura);
            _repoMock.Setup(r => r.GetCaixaAbertoAsync()).ReturnsAsync(caixa);
            _repoMock.Setup(r => r.GetTotalDinheiroLiquidoByCaixaAsync(caixa.CaixaId)).ReturnsAsync(dinheiroLiquido);
            _repoMock.Setup(r => r.GetMovimentacoesByCaixaAsync(caixa.CaixaId)).ReturnsAsync(movimentacoes.ToList());
            _repoMock.Setup(r => r.AddMovimentacaoAsync(It.IsAny<MovimentacaoCaixa>())).ReturnsAsync(1);
            return caixa;
        }

        [Theory]
        [InlineData(null)]
        [InlineData("")]
        [InlineData("   ")]
        public async Task AddMovimentacaoAsync_SemDescricao_LancaArgumentException(string? descricao)
        {
            var caixa = ArrangeGaveta(100m, 0m);

            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.AddMovimentacaoAsync(caixa.CaixaId, MovimentacaoTipo.Suprimento, descricao, 10m));
            ex.ParamName.Should().Be("descricao");
        }

        [Fact]
        public async Task AddMovimentacaoAsync_SangriaAcimaDoDinheiroNaGaveta_LancaBusinessException()
        {
            // gaveta = 100 abertura + 50 em dinheiro − 30 já retirados = 120
            var caixa = ArrangeGaveta(100m, 50m, TestData.CreateMovimentacao(MovimentacaoTipo.Sangria, 30m));

            var act = () => _service.AddMovimentacaoAsync(caixa.CaixaId, MovimentacaoTipo.Sangria, "Depósito", 130m);

            var ex = (await act.Should().ThrowAsync<StoreSyncBack.Errors.BusinessException>()).Which;
            ex.Code.Should().Be("insufficient_cash");
            ex.Extensions["available"].Should().Be(120m);
            _repoMock.Verify(r => r.AddMovimentacaoAsync(It.IsAny<MovimentacaoCaixa>()), Times.Never);
        }

        [Fact]
        public async Task AddMovimentacaoAsync_SangriaDeTodoODinheiro_Permite()
        {
            var caixa = ArrangeGaveta(100m, 50m, TestData.CreateMovimentacao(MovimentacaoTipo.Sangria, 30m));

            await _service.AddMovimentacaoAsync(caixa.CaixaId, MovimentacaoTipo.Sangria, "Depósito", 120m);

            _repoMock.Verify(r => r.AddMovimentacaoAsync(It.IsAny<MovimentacaoCaixa>()), Times.Once);
        }

        [Fact]
        public async Task AddMovimentacaoAsync_SuprimentoDeQualquerValor_Permite()
        {
            var caixa = ArrangeGaveta(0m, 0m);

            await _service.AddMovimentacaoAsync(caixa.CaixaId, MovimentacaoTipo.Suprimento, "Troco inicial", 500m);

            _repoMock.Verify(r => r.AddMovimentacaoAsync(It.IsAny<MovimentacaoCaixa>()), Times.Once);
        }

        #endregion

        #region Observação no fechamento (C5) e totais por forma (C2)

        [Fact]
        public async Task FecharCaixaAsync_ComObservacao_GravaObservacao()
        {
            var caixa = TestData.CreateCaixa(status: CaixaStatus.Aberto, valorAbertura: 100m);
            _repoMock.Setup(r => r.GetByIdAsync(caixa.CaixaId)).ReturnsAsync(caixa);
            _repoMock.Setup(r => r.GetVendasByCaixaAsync(caixa.CaixaId)).ReturnsAsync(new List<Sale>());
            _repoMock.Setup(r => r.GetMovimentacoesByCaixaAsync(caixa.CaixaId)).ReturnsAsync(new List<MovimentacaoCaixa>());
            _repoMock.Setup(r => r.FecharAsync(It.IsAny<Guid>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal>(), It.IsAny<decimal?>(), It.IsAny<decimal?>(), It.IsAny<string?>())).ReturnsAsync(1);

            await _service.FecharCaixaAsync(caixa.CaixaId, 95m, "  Faltou R$ 5 de troco dado errado  ");

            _repoMock.Verify(r => r.FecharAsync(caixa.CaixaId, 95m, 0m, 0m, 0m, 5m, null, "Faltou R$ 5 de troco dado errado"), Times.Once);
        }

        [Fact]
        public async Task GetCaixaAbertoAsync_PreencheTotaisPorFormaDePagamento()
        {
            var caixa = ArrangeGaveta(100m, 50m);
            var totais = new List<CaixaTotalFormaPagamento>
            {
                new() { PaymentMethodId = Guid.NewGuid(), Name = "Pix", Type = PaymentMethodType.Pix, Total = 80m, Quantidade = 2 },
                new() { PaymentMethodId = Guid.NewGuid(), Name = "Dinheiro", Type = PaymentMethodType.Cash, Total = 80m, Quantidade = 1 }
            };
            _repoMock.Setup(r => r.GetTotaisPorFormaPagamentoAsync(caixa.CaixaId)).ReturnsAsync(totais);

            var result = await _service.GetCaixaAbertoAsync();

            result!.TotaisPorFormaPagamento.Should().BeEquivalentTo(totais);
        }

        #endregion
    }
}
