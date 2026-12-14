using FluentAssertions;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Services;
using StoreSyncBack.Tests.Fixtures;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    public class SaleServiceTests
    {
        private readonly Mock<ISaleRepository> _repoMock;
        private readonly Mock<ISalePaymentRepository> _salePaymentRepoMock;
        private readonly Mock<ICaixaRepository> _caixaRepoMock;
        private readonly Mock<IClientRepository> _clientRepoMock;
        private readonly SaleService _service;

        public SaleServiceTests()
        {
            _repoMock = new Mock<ISaleRepository>();
            _salePaymentRepoMock = new Mock<ISalePaymentRepository>();
            _caixaRepoMock = new Mock<ICaixaRepository>();
            _clientRepoMock = new Mock<IClientRepository>();
            // Por padrão, simula um caixa aberto para não quebrar testes existentes
            _caixaRepoMock.Setup(r => r.GetCaixaAbertoAsync()).ReturnsAsync(TestData.CreateCaixa());
            _service = new SaleService(_repoMock.Object, _salePaymentRepoMock.Object, _caixaRepoMock.Object, _clientRepoMock.Object);
        }

        private static SalePayment Pago(int tipo, decimal valor) => new()
        {
            SalePaymentId = Guid.NewGuid(),
            Amount = valor,
            PaymentMethod = TestData.CreatePaymentMethod(type: tipo)
        };

        private Sale ArrangeFinalizar(decimal total, params SalePayment[] pagamentos)
        {
            var sale = TestData.CreateSale(totalAmount: total, status: SaleStatus.Aberta);
            sale.Items = TestData.CreateSaleItems(1);
            sale.Payments = pagamentos.ToList();
            _repoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _salePaymentRepoMock.Setup(r => r.GetTotalPaidBySaleIdAsync(sale.SaleId)).ReturnsAsync(pagamentos.Sum(p => p.Amount));
            _repoMock.Setup(r => r.FinalizeSaleAsync(sale.SaleId, It.IsAny<decimal>())).ReturnsAsync(1);
            return sale;
        }

        #region Troco só com dinheiro (V2), retentativa (V5) e cliente bloqueado (V4)

        [Fact]
        public async Task FinalizeSaleAsync_ExcedenteSemDinheiro_LancaBusinessException()
        {
            var sale = ArrangeFinalizar(100m, Pago(PaymentMethodType.Pix, 150m));

            var act = () => _service.FinalizeSaleAsync(sale.SaleId);

            (await act.Should().ThrowAsync<StoreSyncBack.Errors.BusinessException>()).Which.Code.Should().Be("change_without_cash");
            _repoMock.Verify(r => r.FinalizeSaleAsync(It.IsAny<Guid>(), It.IsAny<decimal>()), Times.Never);
        }

        [Fact]
        public async Task FinalizeSaleAsync_TrocoMaiorQueODinheiroRecebido_LancaBusinessException()
        {
            // pagou 20 em dinheiro + 130 no Pix para uma venda de 100: troco de 50 não sai de 20 em dinheiro
            var sale = ArrangeFinalizar(100m, Pago(PaymentMethodType.Cash, 20m), Pago(PaymentMethodType.Pix, 130m));

            var act = () => _service.FinalizeSaleAsync(sale.SaleId);

            await act.Should().ThrowAsync<StoreSyncBack.Errors.BusinessException>();
        }

        [Fact]
        public async Task FinalizeSaleAsync_PixMaisDinheiroComTroco_Finaliza()
        {
            var sale = ArrangeFinalizar(100m, Pago(PaymentMethodType.Pix, 60m), Pago(PaymentMethodType.Cash, 50m));

            await _service.FinalizeSaleAsync(sale.SaleId);

            _repoMock.Verify(r => r.FinalizeSaleAsync(sale.SaleId, 10m), Times.Once);
        }

        [Fact]
        public async Task FinalizeSaleAsync_VendaJaFinalizada_RespondeSucessoSemRefinalizar()
        {
            // o app repete o pedido quando a resposta se perde na rede
            var sale = TestData.CreateSale(totalAmount: 100m, status: SaleStatus.Finalizada);
            _repoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);

            var result = await _service.FinalizeSaleAsync(sale.SaleId);

            result.Should().Be(1);
            _repoMock.Verify(r => r.FinalizeSaleAsync(It.IsAny<Guid>(), It.IsAny<decimal>()), Times.Never);
        }

        [Fact]
        public async Task FinalizeSaleAsync_VendaCancelada_LancaInvalidOperationException()
        {
            var sale = TestData.CreateSale(totalAmount: 100m, status: SaleStatus.Cancelada);
            _repoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);

            await Assert.ThrowsAsync<InvalidOperationException>(() => _service.FinalizeSaleAsync(sale.SaleId));
        }

        [Fact]
        public async Task CreateSaleAsync_ClienteBloqueado_LancaBusinessException()
        {
            var client = TestData.CreateClient(ClientStatus.Bloqueado);
            _clientRepoMock.Setup(r => r.GetClientByIdAsync(client.ClientId)).ReturnsAsync(client);
            var sale = TestData.CreateSale();
            sale.ClientId = client.ClientId;

            var act = () => _service.CreateSaleAsync(sale);

            (await act.Should().ThrowAsync<StoreSyncBack.Errors.BusinessException>()).Which.Code.Should().Be("client_blocked");
            _repoMock.Verify(r => r.CreateSaleAsync(It.IsAny<Sale>()), Times.Never);
        }

        [Fact]
        public async Task CreateSaleAsync_ClienteInexistente_LancaArgumentException()
        {
            _clientRepoMock.Setup(r => r.GetClientByIdAsync(It.IsAny<Guid>())).ReturnsAsync((Client?)null);
            var sale = TestData.CreateSale();
            sale.ClientId = Guid.NewGuid();

            await Assert.ThrowsAsync<ArgumentException>(() => _service.CreateSaleAsync(sale));
        }

        [Fact]
        public async Task CreateSaleAsync_ClienteInativo_Permite()
        {
            var client = TestData.CreateClient(ClientStatus.Inativo);
            _clientRepoMock.Setup(r => r.GetClientByIdAsync(client.ClientId)).ReturnsAsync(client);
            _repoMock.Setup(r => r.CreateSaleAsync(It.IsAny<Sale>())).ReturnsAsync(Guid.NewGuid());
            var sale = TestData.CreateSale();
            sale.ClientId = client.ClientId;

            await _service.CreateSaleAsync(sale);

            _repoMock.Verify(r => r.CreateSaleAsync(It.IsAny<Sale>()), Times.Once);
        }

        [Fact]
        public async Task UpdateSaleAsync_TrocaParaClienteBloqueado_LancaBusinessException()
        {
            var existente = TestData.CreateSale(status: SaleStatus.Aberta);
            var client = TestData.CreateClient(ClientStatus.Bloqueado);
            _repoMock.Setup(r => r.GetSaleByIdAsync(existente.SaleId)).ReturnsAsync(existente);
            _clientRepoMock.Setup(r => r.GetClientByIdAsync(client.ClientId)).ReturnsAsync(client);
            var update = new Sale { SaleId = existente.SaleId, EmployeeId = existente.EmployeeId, ClientId = client.ClientId };

            Func<Task> act = () => _service.UpdateSaleAsync(update);

            await act.Should().ThrowAsync<StoreSyncBack.Errors.BusinessException>();
        }

        [Fact]
        public async Task UpdateSaleAsync_ClienteQueJaEstavaNaVendaFoiBloqueado_PermiteEditarOResto()
        {
            var client = TestData.CreateClient(ClientStatus.Bloqueado);
            var existente = TestData.CreateSale(status: SaleStatus.Aberta);
            existente.ClientId = client.ClientId;
            _repoMock.Setup(r => r.GetSaleByIdAsync(existente.SaleId)).ReturnsAsync(existente);
            _repoMock.Setup(r => r.UpdateSaleAsync(It.IsAny<Sale>())).ReturnsAsync(1);
            var update = new Sale { SaleId = existente.SaleId, EmployeeId = existente.EmployeeId, ClientId = client.ClientId, Discount = 5m };

            await _service.UpdateSaleAsync(update);

            _repoMock.Verify(r => r.UpdateSaleAsync(It.IsAny<Sale>()), Times.Once);
        }

        #endregion

        #region CreateSaleAsync

        [Fact]
        public async Task CreateSaleAsync_DadosValidos_CriaVendaAberta()
        {
            var sale = TestData.CreateSale();
            _repoMock.Setup(r => r.CreateSaleAsync(It.IsAny<Sale>())).ReturnsAsync(Guid.NewGuid());

            var result = await _service.CreateSaleAsync(sale);

            result.Should().Be(1);
            _repoMock.Verify(r => r.CreateSaleAsync(It.Is<Sale>(s =>
                s.Status == SaleStatus.Aberta && s.TotalAmount == 0)), Times.Once);
        }

        [Fact]
        public async Task CreateSaleAsync_SaleNull_LancaArgumentNullException()
        {
            await Assert.ThrowsAsync<ArgumentNullException>(() =>
                _service.CreateSaleAsync(null!));
        }

        [Fact]
        public async Task CreateSaleAsync_EmployeeIdVazio_LancaArgumentException()
        {
            var sale = TestData.CreateSale();
            sale.EmployeeId = Guid.Empty;

            await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.CreateSaleAsync(sale));
        }

        [Fact]
        public async Task CreateSaleAsync_SemCaixaAberto_LancaInvalidOperationException()
        {
            _caixaRepoMock.Setup(r => r.GetCaixaAbertoAsync()).ReturnsAsync((Caixa?)null);
            var sale = TestData.CreateSale();

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _service.CreateSaleAsync(sale));
        }

        #endregion

        #region UpdateSaleAsync

        [Fact]
        public async Task UpdateSaleAsync_VendaAberta_AtualizaComSucesso()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Aberta);
            _repoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _repoMock.Setup(r => r.UpdateSaleAsync(It.IsAny<Sale>())).ReturnsAsync(1);

            var result = await _service.UpdateSaleAsync(sale);

            result.Should().Be(1);
        }

        [Fact]
        public async Task UpdateSaleAsync_VendaFinalizada_LancaInvalidOperationException()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Finalizada);
            _repoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _service.UpdateSaleAsync(sale));
        }

        [Fact]
        public async Task UpdateSaleAsync_SaleIdVazio_LancaArgumentException()
        {
            var sale = TestData.CreateSale();
            sale.SaleId = Guid.Empty;

            await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.UpdateSaleAsync(sale));
        }

        #endregion

        #region FinalizeSaleAsync

        [Fact]
        public async Task FinalizeSaleAsync_SaleIdVazio_LancaArgumentException()
        {
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.FinalizeSaleAsync(Guid.Empty));
        }

        [Fact]
        public async Task FinalizeSaleAsync_PagamentoInsuficiente_LancaInvalidOperationException()
        {
            var sale = TestData.CreateSale(totalAmount: 100, status: SaleStatus.Aberta);
            sale.Items = TestData.CreateSaleItems(1);
            _repoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _salePaymentRepoMock.Setup(r => r.GetTotalPaidBySaleIdAsync(sale.SaleId)).ReturnsAsync(80m);

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _service.FinalizeSaleAsync(sale.SaleId));

            ex.Message.Should().Contain("Pagamento insuficiente");
        }

        [Fact]
        public async Task FinalizeSaleAsync_SemPagamentos_LancaInvalidOperationException()
        {
            var sale = TestData.CreateSale(totalAmount: 100, status: SaleStatus.Aberta);
            sale.Items = TestData.CreateSaleItems(1);
            _repoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _salePaymentRepoMock.Setup(r => r.GetTotalPaidBySaleIdAsync(sale.SaleId)).ReturnsAsync(0m);

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _service.FinalizeSaleAsync(sale.SaleId));
        }

        [Fact]
        public async Task FinalizeSaleAsync_PagamentoExato_TrocoZero()
        {
            var sale = TestData.CreateSale(totalAmount: 100, status: SaleStatus.Aberta);
            sale.Items = TestData.CreateSaleItems(1);
            _repoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _salePaymentRepoMock.Setup(r => r.GetTotalPaidBySaleIdAsync(sale.SaleId)).ReturnsAsync(100m);
            _repoMock.Setup(r => r.FinalizeSaleAsync(sale.SaleId, 0m)).ReturnsAsync(1);

            var result = await _service.FinalizeSaleAsync(sale.SaleId);

            result.Should().Be(1);
            _repoMock.Verify(r => r.FinalizeSaleAsync(sale.SaleId, 0m), Times.Once);
        }

        [Fact]
        public async Task FinalizeSaleAsync_PagamentoExcedente_CalculaTroco()
        {
            var sale = TestData.CreateSale(totalAmount: 100, status: SaleStatus.Aberta);
            sale.Items = TestData.CreateSaleItems(1);
            _repoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            sale.Payments = new List<SalePayment> { Pago(PaymentMethodType.Cash, 150m) };
            _salePaymentRepoMock.Setup(r => r.GetTotalPaidBySaleIdAsync(sale.SaleId)).ReturnsAsync(150m);
            _repoMock.Setup(r => r.FinalizeSaleAsync(sale.SaleId, 50m)).ReturnsAsync(1);

            var result = await _service.FinalizeSaleAsync(sale.SaleId);

            result.Should().Be(1);
            _repoMock.Verify(r => r.FinalizeSaleAsync(sale.SaleId, 50m), Times.Once);
        }

        #endregion

        #region CancelSaleAsync

        [Fact]
        public async Task CancelSaleAsync_SaleIdValido_ChamaRepositorio()
        {
            var saleId = Guid.NewGuid();
            _repoMock.Setup(r => r.CancelSaleAsync(saleId)).ReturnsAsync(1);

            var result = await _service.CancelSaleAsync(saleId);

            result.Should().Be(1);
            _repoMock.Verify(r => r.CancelSaleAsync(saleId), Times.Once);
        }

        [Fact]
        public async Task CancelSaleAsync_SaleIdVazio_LancaArgumentException()
        {
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.CancelSaleAsync(Guid.Empty));
        }

        #endregion
    }
}
