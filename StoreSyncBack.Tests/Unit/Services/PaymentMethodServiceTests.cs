using FluentAssertions;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Services;
using StoreSyncBack.Tests.Fixtures;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    public class PaymentMethodServiceTests
    {
        private readonly Mock<IPaymentMethodRepository> _repoMock;
        private readonly PaymentMethodService _service;

        public PaymentMethodServiceTests()
        {
            _repoMock = new Mock<IPaymentMethodRepository>();
            _service = new PaymentMethodService(_repoMock.Object);
        }

        #region Listagem, status e ordem no PDV (K7/K8)

        [Theory]
        [InlineData(false)]
        [InlineData(true)]
        public async Task GetAllAsync_RepassaFiltroDeInativas(bool incluirInativas)
        {
            _repoMock.Setup(r => r.GetAllAsync(incluirInativas)).ReturnsAsync(new List<PaymentMethod>());

            await _service.GetAllAsync(incluirInativas);

            _repoMock.Verify(r => r.GetAllAsync(incluirInativas), Times.Once);
        }

        [Fact]
        public async Task UpdateAsync_StatusInvalido_LancaArgumentException()
        {
            var pm = TestData.CreatePaymentMethod();
            pm.Status = 7;
            _repoMock.Setup(r => r.GetByIdAsync(pm.PaymentMethodId)).ReturnsAsync(pm);

            await Assert.ThrowsAsync<ArgumentException>(() => _service.UpdateAsync(pm));
        }

        private List<PaymentMethod> ArrangeFormas(int quantidade)
        {
            var formas = Enumerable.Range(0, quantidade).Select(_ => TestData.CreatePaymentMethod()).ToList();
            _repoMock.Setup(r => r.GetAllAsync(true)).ReturnsAsync(formas);
            return formas;
        }

        [Fact]
        public async Task ReorderAsync_ListaCompleta_GravaNaOrdemRecebida()
        {
            var formas = ArrangeFormas(3);
            var novaOrdem = new List<Guid> { formas[2].PaymentMethodId, formas[0].PaymentMethodId, formas[1].PaymentMethodId };

            await _service.ReorderAsync(novaOrdem);

            _repoMock.Verify(r => r.UpdateSortOrderAsync(It.Is<IReadOnlyList<Guid>>(ids => ids.SequenceEqual(novaOrdem))), Times.Once);
        }

        [Fact]
        public async Task ReorderAsync_IdRepetido_LancaArgumentException()
        {
            var formas = ArrangeFormas(2);
            var ordem = new List<Guid> { formas[0].PaymentMethodId, formas[0].PaymentMethodId };

            await Assert.ThrowsAsync<ArgumentException>(() => _service.ReorderAsync(ordem));
            _repoMock.Verify(r => r.UpdateSortOrderAsync(It.IsAny<IReadOnlyList<Guid>>()), Times.Never);
        }

        [Fact]
        public async Task ReorderAsync_ListaIncompletaOuComIdDesconhecido_LancaArgumentException()
        {
            var formas = ArrangeFormas(3);

            await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.ReorderAsync(new List<Guid> { formas[0].PaymentMethodId, formas[1].PaymentMethodId }));
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.ReorderAsync(new List<Guid> { formas[0].PaymentMethodId, formas[1].PaymentMethodId, Guid.NewGuid() }));
        }

        #endregion

        #region CreateAsync

        [Fact]
        public async Task CreateAsync_DadosValidos_CriaMétodo()
        {
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.Cash);
            _repoMock.Setup(r => r.CreateAsync(It.IsAny<PaymentMethod>())).ReturnsAsync(pm.PaymentMethodId);

            var result = await _service.CreateAsync(pm);

            result.Should().Be(1);
            _repoMock.Verify(r => r.CreateAsync(pm), Times.Once);
        }

        [Fact]
        public async Task CreateAsync_NomeVazio_LancaArgumentException()
        {
            var pm = TestData.CreatePaymentMethod();
            pm.Name = "";

            await Assert.ThrowsAsync<ArgumentException>(() => _service.CreateAsync(pm));
        }

        [Fact]
        public async Task CreateAsync_TipoInvalido_LancaArgumentException()
        {
            var pm = TestData.CreatePaymentMethod();
            pm.Type = 99;

            await Assert.ThrowsAsync<ArgumentException>(() => _service.CreateAsync(pm));
        }

        [Fact]
        public async Task CreateAsync_TipoDinheiroComTaxa_LancaInvalidOperationException()
        {
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.Cash);
            pm.Rates = new List<PaymentMethodRate> { TestData.CreatePaymentMethodRate() };

            await Assert.ThrowsAsync<InvalidOperationException>(() => _service.CreateAsync(pm));
        }

        [Fact]
        public async Task CreateAsync_TipoPixComTaxa_LancaInvalidOperationException()
        {
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.Pix);
            pm.Rates = new List<PaymentMethodRate> { TestData.CreatePaymentMethodRate() };

            await Assert.ThrowsAsync<InvalidOperationException>(() => _service.CreateAsync(pm));
        }

        [Fact]
        public async Task CreateAsync_TipoCartaoSemTaxa_Permitido()
        {
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.CreditCard);
            pm.Rates = null;
            _repoMock.Setup(r => r.CreateAsync(It.IsAny<PaymentMethod>())).ReturnsAsync(pm.PaymentMethodId);

            var result = await _service.CreateAsync(pm);

            result.Should().Be(1);
        }

        #endregion

        #region UpdateAsync

        [Fact]
        public async Task UpdateAsync_MetodoNaoEncontrado_LancaArgumentException()
        {
            var pm = TestData.CreatePaymentMethod();
            _repoMock.Setup(r => r.GetByIdAsync(pm.PaymentMethodId)).ReturnsAsync((PaymentMethod?)null);

            await Assert.ThrowsAsync<ArgumentException>(() => _service.UpdateAsync(pm));
        }

        [Fact]
        public async Task UpdateAsync_AlterarTipoParaPixComTaxasExistentes_LancaInvalidOperationException()
        {
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.Pix);
            var existing = TestData.CreatePaymentMethod(type: PaymentMethodType.CreditCard);
            existing.PaymentMethodId = pm.PaymentMethodId;
            existing.Rates = new List<PaymentMethodRate> { TestData.CreatePaymentMethodRate() };

            _repoMock.Setup(r => r.GetByIdAsync(pm.PaymentMethodId)).ReturnsAsync(existing);

            await Assert.ThrowsAsync<InvalidOperationException>(() => _service.UpdateAsync(pm));
        }

        #endregion

        #region DeleteAsync

        [Fact]
        public async Task DeleteAsync_MetodoUsadoEmVenda_LancaInvalidOperationException()
        {
            var id = Guid.NewGuid();
            _repoMock.Setup(r => r.IsUsedInSalesAsync(id)).ReturnsAsync(true);

            var act = () => _service.DeleteAsync(id);

            (await act.Should().ThrowAsync<StoreSyncBack.Errors.BusinessException>()).Which.Code.Should().Be("payment_method_in_use");
            _repoMock.Verify(r => r.DeleteAsync(It.IsAny<Guid>()), Times.Never);
        }

        [Fact]
        public async Task DeleteAsync_MetodoNaoUsado_ChamaRepositorioDelete()
        {
            var id = Guid.NewGuid();
            _repoMock.Setup(r => r.IsUsedInSalesAsync(id)).ReturnsAsync(false);
            _repoMock.Setup(r => r.DeleteAsync(id)).ReturnsAsync(1);

            var result = await _service.DeleteAsync(id);

            result.Should().Be(1);
            _repoMock.Verify(r => r.DeleteAsync(id), Times.Once);
        }

        #endregion

        #region AddRateAsync

        [Fact]
        public async Task AddRateAsync_TipoDinheiro_LancaInvalidOperationException()
        {
            var methodId = Guid.NewGuid();
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.Cash);
            pm.PaymentMethodId = methodId;
            pm.Rates = new List<PaymentMethodRate>();
            _repoMock.Setup(r => r.GetByIdAsync(methodId)).ReturnsAsync(pm);

            var rate = TestData.CreatePaymentMethodRate();

            await Assert.ThrowsAsync<InvalidOperationException>(() => _service.AddRateAsync(methodId, rate));
        }

        [Fact]
        public async Task AddRateAsync_TipoPix_LancaInvalidOperationException()
        {
            var methodId = Guid.NewGuid();
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.Pix);
            pm.PaymentMethodId = methodId;
            pm.Rates = new List<PaymentMethodRate>();
            _repoMock.Setup(r => r.GetByIdAsync(methodId)).ReturnsAsync(pm);

            var rate = TestData.CreatePaymentMethodRate();

            await Assert.ThrowsAsync<InvalidOperationException>(() => _service.AddRateAsync(methodId, rate));
        }

        [Fact]
        public async Task AddRateAsync_ParcelaDuplicada_LancaInvalidOperationException()
        {
            var methodId = Guid.NewGuid();
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.CreditCard);
            pm.PaymentMethodId = methodId;
            pm.Rates = new List<PaymentMethodRate> { TestData.CreatePaymentMethodRate(installments: 2) };
            _repoMock.Setup(r => r.GetByIdAsync(methodId)).ReturnsAsync(pm);

            var rate = TestData.CreatePaymentMethodRate(installments: 2);

            await Assert.ThrowsAsync<InvalidOperationException>(() => _service.AddRateAsync(methodId, rate));
        }

        [Fact]
        public async Task AddRateAsync_DadosValidos_CriaTaxa()
        {
            var methodId = Guid.NewGuid();
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.CreditCard);
            pm.PaymentMethodId = methodId;
            pm.Rates = new List<PaymentMethodRate>();
            _repoMock.Setup(r => r.GetByIdAsync(methodId)).ReturnsAsync(pm);
            _repoMock.Setup(r => r.AddRateAsync(It.IsAny<PaymentMethodRate>())).ReturnsAsync(Guid.NewGuid());

            var rate = TestData.CreatePaymentMethodRate(installments: 3, ratePercentage: 2.5m);

            var result = await _service.AddRateAsync(methodId, rate);

            result.Should().Be(1);
            _repoMock.Verify(r => r.AddRateAsync(rate), Times.Once);
        }

        [Fact]
        public async Task AddRateAsync_ParcelaMenorQueUm_LancaArgumentException()
        {
            var methodId = Guid.NewGuid();
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.CreditCard);
            pm.PaymentMethodId = methodId;
            pm.Rates = new List<PaymentMethodRate>();
            _repoMock.Setup(r => r.GetByIdAsync(methodId)).ReturnsAsync(pm);

            var rate = TestData.CreatePaymentMethodRate(installments: 0);

            await Assert.ThrowsAsync<ArgumentException>(() => _service.AddRateAsync(methodId, rate));
        }

        [Fact]
        public async Task AddRateAsync_TaxaNegativa_LancaArgumentException()
        {
            var methodId = Guid.NewGuid();
            var pm = TestData.CreatePaymentMethod(type: PaymentMethodType.DebitCard);
            pm.PaymentMethodId = methodId;
            pm.Rates = new List<PaymentMethodRate>();
            _repoMock.Setup(r => r.GetByIdAsync(methodId)).ReturnsAsync(pm);

            var rate = TestData.CreatePaymentMethodRate(ratePercentage: -1m);

            await Assert.ThrowsAsync<ArgumentException>(() => _service.AddRateAsync(methodId, rate));
        }

        #endregion
    }
}
