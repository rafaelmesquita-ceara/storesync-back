using FluentAssertions;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Services;
using StoreSyncBack.Tests.Fixtures;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    public class SalePaymentServiceTests
    {
        private readonly Mock<ISalePaymentRepository> _repoMock;
        private readonly Mock<ISaleRepository> _saleRepoMock;
        private readonly Mock<IPaymentMethodRepository> _pmRepoMock;
        private readonly SalePaymentService _service;

        public SalePaymentServiceTests()
        {
            _repoMock = new Mock<ISalePaymentRepository>();
            _saleRepoMock = new Mock<ISaleRepository>();
            _pmRepoMock = new Mock<IPaymentMethodRepository>();
            _service = new SalePaymentService(_repoMock.Object, _saleRepoMock.Object, _pmRepoMock.Object);
        }

        #region GetAllSalePaymentsAsync

        [Fact]
        public async Task GetAllSalePaymentsAsync_Valido_RetornaPaginado()
        {
            var payments = new List<SalePayment>
            {
                TestData.CreateSalePayment(amount: 100),
                TestData.CreateSalePayment(amount: 200)
            };
            var expected = new PaginatedResult<SalePayment>
            {
                Items = payments,
                TotalCount = 2,
                Limit = 50,
                Offset = 0
            };

            _repoMock.Setup(r => r.GetAllSalePaymentsAsync(50, 0)).ReturnsAsync(expected);

            var result = await _service.GetAllSalePaymentsAsync(50, 0);

            result.Items.Should().HaveCount(2);
            result.TotalCount.Should().Be(2);
            _repoMock.Verify(r => r.GetAllSalePaymentsAsync(50, 0), Times.Once);
        }

        #endregion

        #region AddPaymentAsync

        [Fact]
        public async Task AddPaymentAsync_ValorZero_LancaArgumentException()
        {
            var payment = TestData.CreateSalePayment(amount: 0);

            await Assert.ThrowsAsync<ArgumentException>(() => _service.AddPaymentAsync(payment));
        }

        [Fact]
        public async Task AddPaymentAsync_ValorNegativo_LancaArgumentException()
        {
            var payment = TestData.CreateSalePayment(amount: -50);

            await Assert.ThrowsAsync<ArgumentException>(() => _service.AddPaymentAsync(payment));
        }

        [Fact]
        public async Task AddPaymentAsync_VendaNaoEncontrada_LancaArgumentException()
        {
            var payment = TestData.CreateSalePayment();
            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(payment.SaleId)).ReturnsAsync((Sale?)null);

            await Assert.ThrowsAsync<ArgumentException>(() => _service.AddPaymentAsync(payment));
        }

        [Fact]
        public async Task AddPaymentAsync_VendaFinalizada_LancaInvalidOperationException()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Finalizada);
            var payment = TestData.CreateSalePayment();
            payment.SaleId = sale.SaleId;
            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);

            await Assert.ThrowsAsync<InvalidOperationException>(() => _service.AddPaymentAsync(payment));
        }

        [Fact]
        public async Task AddPaymentAsync_VendaCancelada_LancaInvalidOperationException()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Cancelada);
            var payment = TestData.CreateSalePayment();
            payment.SaleId = sale.SaleId;
            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);

            await Assert.ThrowsAsync<InvalidOperationException>(() => _service.AddPaymentAsync(payment));
        }

        [Fact]
        public async Task AddPaymentAsync_MetodoNaoEncontrado_LancaArgumentException()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Aberta);
            sale.TotalAmount = 1000m;
            var payment = TestData.CreateSalePayment();
            payment.SaleId = sale.SaleId;
            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _pmRepoMock.Setup(r => r.GetByIdAsync(payment.PaymentMethodId)).ReturnsAsync((PaymentMethod?)null);

            await Assert.ThrowsAsync<ArgumentException>(() => _service.AddPaymentAsync(payment));
        }

        [Fact]
        public async Task AddPaymentAsync_TipoDinheiro_IgnoraParcelasETaxa()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Aberta);
            sale.TotalAmount = 1000m;
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.Cash);
            var payment = TestData.CreateSalePayment(amount: 100);
            payment.SaleId = sale.SaleId;
            payment.PaymentMethodId = pm.PaymentMethodId;
            payment.Installments = 3;
            payment.SurchargeApplied = true;
            payment.SurchargeAmount = 10;

            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _pmRepoMock.Setup(r => r.GetByIdAsync(pm.PaymentMethodId)).ReturnsAsync(pm);
            _repoMock.Setup(r => r.CreateAsync(It.IsAny<SalePayment>())).ReturnsAsync(Guid.NewGuid());

            await _service.AddPaymentAsync(payment);

            _repoMock.Verify(r => r.CreateAsync(It.Is<SalePayment>(p =>
                p.Installments == 1 && !p.SurchargeApplied && p.SurchargeAmount == 0)), Times.Once);
        }

        [Fact]
        public async Task AddPaymentAsync_TipoPix_IgnoraParcelasETaxa()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Aberta);
            sale.TotalAmount = 1000m;
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.Pix);
            var payment = TestData.CreateSalePayment(amount: 50);
            payment.SaleId = sale.SaleId;
            payment.PaymentMethodId = pm.PaymentMethodId;
            payment.Installments = 2;
            payment.SurchargeApplied = true;
            payment.SurchargeAmount = 5;

            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _pmRepoMock.Setup(r => r.GetByIdAsync(pm.PaymentMethodId)).ReturnsAsync(pm);
            _repoMock.Setup(r => r.CreateAsync(It.IsAny<SalePayment>())).ReturnsAsync(Guid.NewGuid());

            await _service.AddPaymentAsync(payment);

            _repoMock.Verify(r => r.CreateAsync(It.Is<SalePayment>(p =>
                p.Installments == 1 && !p.SurchargeApplied && p.SurchargeAmount == 0)), Times.Once);
        }

        [Fact]
        public async Task AddPaymentAsync_CartaoComTaxaRepassada_IncrementaAdditionDaVenda()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Aberta);
            sale.TotalAmount = 1000m;
            sale.Addition = 0;
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.CreditCard);
            var payment = TestData.CreateSalePayment(amount: 100, surchargeApplied: true);
            payment.SurchargeAmount = 5;
            payment.SaleId = sale.SaleId;
            payment.PaymentMethodId = pm.PaymentMethodId;

            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _pmRepoMock.Setup(r => r.GetByIdAsync(pm.PaymentMethodId)).ReturnsAsync(pm);
            _saleRepoMock.Setup(r => r.UpdateSaleAsync(It.IsAny<Sale>())).ReturnsAsync(1);
            _repoMock.Setup(r => r.CreateAsync(It.IsAny<SalePayment>())).ReturnsAsync(Guid.NewGuid());

            await _service.AddPaymentAsync(payment);

            _saleRepoMock.Verify(r => r.UpdateSaleAsync(It.Is<Sale>(s => s.Addition == 5)), Times.Once);
        }

        [Fact]
        public async Task AddPaymentAsync_CartaoSemRepasse_NaoAlteraAddition()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Aberta);
            sale.TotalAmount = 1000m;
            sale.Addition = 0;
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.DebitCard);
            var payment = TestData.CreateSalePayment(amount: 100, surchargeApplied: false);
            payment.SurchargeAmount = 0;
            payment.SaleId = sale.SaleId;
            payment.PaymentMethodId = pm.PaymentMethodId;

            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _pmRepoMock.Setup(r => r.GetByIdAsync(pm.PaymentMethodId)).ReturnsAsync(pm);
            _repoMock.Setup(r => r.CreateAsync(It.IsAny<SalePayment>())).ReturnsAsync(Guid.NewGuid());

            await _service.AddPaymentAsync(payment);

            _saleRepoMock.Verify(r => r.UpdateSaleAsync(It.IsAny<Sale>()), Times.Never);
        }

        [Fact]
        public async Task AddPaymentAsync_DadosValidos_CriaRegistroNoBanco()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Aberta);
            sale.TotalAmount = 1000m;
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.Cash);
            var payment = TestData.CreateSalePayment(amount: 150);
            payment.SaleId = sale.SaleId;
            payment.PaymentMethodId = pm.PaymentMethodId;

            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _pmRepoMock.Setup(r => r.GetByIdAsync(pm.PaymentMethodId)).ReturnsAsync(pm);
            _repoMock.Setup(r => r.CreateAsync(It.IsAny<SalePayment>())).ReturnsAsync(Guid.NewGuid());

            var result = await _service.AddPaymentAsync(payment);

            result.Should().Be(1);
            _repoMock.Verify(r => r.CreateAsync(It.IsAny<SalePayment>()), Times.Once);
        }

        #endregion

        #region RemovePaymentAsync

        [Fact]
        public async Task RemovePaymentAsync_PagamentoNaoEncontrado_LancaArgumentException()
        {
            var id = Guid.NewGuid();
            _repoMock.Setup(r => r.GetByIdAsync(id)).ReturnsAsync((SalePayment?)null);

            await Assert.ThrowsAsync<ArgumentException>(() => _service.RemovePaymentAsync(id));
        }

        [Fact]
        public async Task RemovePaymentAsync_VendaFinalizada_LancaInvalidOperationException()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Finalizada);
            var payment = TestData.CreateSalePayment();
            payment.SaleId = sale.SaleId;

            _repoMock.Setup(r => r.GetByIdAsync(payment.SalePaymentId)).ReturnsAsync(payment);
            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _service.RemovePaymentAsync(payment.SalePaymentId));
        }

        [Fact]
        public async Task RemovePaymentAsync_ComTaxaRepassada_SubtraiSurchargeDoAddition()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Aberta);
            sale.TotalAmount = 1000m;
            sale.Addition = 10;
            var payment = TestData.CreateSalePayment(surchargeApplied: true);
            payment.SurchargeAmount = 5;
            payment.SaleId = sale.SaleId;

            _repoMock.Setup(r => r.GetByIdAsync(payment.SalePaymentId)).ReturnsAsync(payment);
            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _saleRepoMock.Setup(r => r.UpdateSaleAsync(It.IsAny<Sale>())).ReturnsAsync(1);
            _repoMock.Setup(r => r.DeleteAsync(payment.SalePaymentId)).ReturnsAsync(1);

            await _service.RemovePaymentAsync(payment.SalePaymentId);

            _saleRepoMock.Verify(r => r.UpdateSaleAsync(It.Is<Sale>(s => s.Addition == 5)), Times.Once);
        }

        [Fact]
        public async Task RemovePaymentAsync_SemTaxaRepassada_NaoAlteraAddition()
        {
            var sale = TestData.CreateSale(status: SaleStatus.Aberta);
            sale.TotalAmount = 1000m;
            sale.Addition = 0;
            var payment = TestData.CreateSalePayment(surchargeApplied: false);
            payment.SurchargeAmount = 0;
            payment.SaleId = sale.SaleId;

            _repoMock.Setup(r => r.GetByIdAsync(payment.SalePaymentId)).ReturnsAsync(payment);
            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _repoMock.Setup(r => r.DeleteAsync(payment.SalePaymentId)).ReturnsAsync(1);

            await _service.RemovePaymentAsync(payment.SalePaymentId);

            _saleRepoMock.Verify(r => r.UpdateSaleAsync(It.IsAny<Sale>()), Times.Never);
        }

        #endregion

        #region Troco só com dinheiro (V2) e taxa repassada no total

        private (Sale sale, PaymentMethod pm) ArrangePagamento(int tipo, decimal total, decimal jaPago)
        {
            var sale = TestData.CreateSale(totalAmount: total, status: SaleStatus.Aberta);
            var pm = TestData.CreatePaymentMethod(type: tipo);
            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _pmRepoMock.Setup(r => r.GetByIdAsync(pm.PaymentMethodId)).ReturnsAsync(pm);
            _repoMock.Setup(r => r.GetTotalPaidBySaleIdAsync(sale.SaleId)).ReturnsAsync(jaPago);
            _repoMock.Setup(r => r.CreateAsync(It.IsAny<SalePayment>())).ReturnsAsync(Guid.NewGuid());
            _saleRepoMock.Setup(r => r.UpdateSaleAsync(It.IsAny<Sale>())).ReturnsAsync(1);
            return (sale, pm);
        }

        private static SalePayment Pagamento(Sale sale, PaymentMethod pm, decimal valor, decimal taxa = 0m) => new()
        {
            SaleId = sale.SaleId,
            PaymentMethodId = pm.PaymentMethodId,
            Amount = valor,
            SurchargeApplied = taxa > 0,
            SurchargeAmount = taxa
        };

        [Fact]
        public async Task AddPaymentAsync_PixAcimaDoRestante_LancaBusinessException()
        {
            var (sale, pm) = ArrangePagamento(PaymentMethodType.Pix, total: 100m, jaPago: 30m);

            var act = () => _service.AddPaymentAsync(Pagamento(sale, pm, 80m));

            var ex = (await act.Should().ThrowAsync<StoreSyncBack.Errors.BusinessException>()).Which;
            ex.Code.Should().Be("change_without_cash");
            ex.Extensions["remaining"].Should().Be(70m);
            _repoMock.Verify(r => r.CreateAsync(It.IsAny<SalePayment>()), Times.Never);
        }

        [Fact]
        public async Task AddPaymentAsync_FormaDesativada_LancaBusinessException()
        {
            var (sale, pm) = ArrangePagamento(PaymentMethodType.Cash, total: 100m, jaPago: 0m);
            pm.Status = PaymentMethodStatus.Inativo;

            var act = () => _service.AddPaymentAsync(Pagamento(sale, pm, 100m));

            (await act.Should().ThrowAsync<StoreSyncBack.Errors.BusinessException>()).Which.Code.Should().Be("payment_method_inactive");
            _repoMock.Verify(r => r.CreateAsync(It.IsAny<SalePayment>()), Times.Never);
        }

        [Fact]
        public async Task AddPaymentAsync_CartaoAteORestante_Permite()
        {
            var (sale, pm) = ArrangePagamento(PaymentMethodType.DebitCard, total: 100m, jaPago: 30m);

            await _service.AddPaymentAsync(Pagamento(sale, pm, 70m));

            _repoMock.Verify(r => r.CreateAsync(It.IsAny<SalePayment>()), Times.Once);
        }

        [Fact]
        public async Task AddPaymentAsync_DinheiroAcimaDoRestante_PermiteParaGerarTroco()
        {
            var (sale, pm) = ArrangePagamento(PaymentMethodType.Cash, total: 100m, jaPago: 30m);

            await _service.AddPaymentAsync(Pagamento(sale, pm, 100m));

            _repoMock.Verify(r => r.CreateAsync(It.IsAny<SalePayment>()), Times.Once);
        }

        [Fact]
        public async Task AddPaymentAsync_CartaoComTaxaRepassada_SomaATaxaNoTotalDaVenda()
        {
            var (sale, pm) = ArrangePagamento(PaymentMethodType.CreditCard, total: 100m, jaPago: 0m);

            // cliente paga 105 = 100 + 5 de taxa repassada
            await _service.AddPaymentAsync(Pagamento(sale, pm, 105m, taxa: 5m));

            _saleRepoMock.Verify(r => r.UpdateSaleAsync(It.Is<Sale>(s => s.Addition == 5m && s.TotalAmount == 105m)), Times.Once);
            _repoMock.Verify(r => r.CreateAsync(It.IsAny<SalePayment>()), Times.Once);
        }

        [Fact]
        public async Task RemovePaymentAsync_ComTaxaRepassada_TiraATaxaDoTotalDaVenda()
        {
            var sale = TestData.CreateSale(totalAmount: 105m, status: SaleStatus.Aberta);
            sale.Addition = 5m;
            var payment = new SalePayment { SalePaymentId = Guid.NewGuid(), SaleId = sale.SaleId, Amount = 105m, SurchargeApplied = true, SurchargeAmount = 5m };
            _repoMock.Setup(r => r.GetByIdAsync(payment.SalePaymentId)).ReturnsAsync(payment);
            _saleRepoMock.Setup(r => r.GetSaleByIdAsync(sale.SaleId)).ReturnsAsync(sale);
            _saleRepoMock.Setup(r => r.UpdateSaleAsync(It.IsAny<Sale>())).ReturnsAsync(1);
            _repoMock.Setup(r => r.DeleteAsync(payment.SalePaymentId)).ReturnsAsync(1);

            await _service.RemovePaymentAsync(payment.SalePaymentId);

            _saleRepoMock.Verify(r => r.UpdateSaleAsync(It.Is<Sale>(s => s.Addition == 0m && s.TotalAmount == 100m)), Times.Once);
        }

        #endregion
    }
}
