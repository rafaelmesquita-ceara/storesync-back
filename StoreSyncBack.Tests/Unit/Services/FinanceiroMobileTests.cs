using System.Text;
using FluentAssertions;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;
using StoreSyncBack.Services;
using StoreSyncBack.Tests.Fixtures;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    /// <summary>Etapa 5 do mobile: edição só de abertos, liquidação (prévia e regras), cadeia de residuais, exportação.</summary>
    public class FinanceiroMobileTests
    {
        private readonly Mock<IFinanceRepository> _repo = new();
        private FinanceService Service() => new(_repo.Object);

        private Finance Arrange(int status = FinanceStatus.Aberto, decimal amount = 2000m, string reference = "NF 8790")
        {
            var finance = TestData.CreateFinanceWithAmount(amount, status);
            finance.Reference = reference;
            _repo.Setup(r => r.GetFinanceByIdAsync(finance.FinanceId)).ReturnsAsync(finance);
            return finance;
        }

        #region Edição (FN3)

        [Theory]
        [InlineData(FinanceStatus.Liquidado)]
        [InlineData(FinanceStatus.LiquidadoParcialmente)]
        public async Task UpdateFinanceAsync_TituloNaoAberto_LancaFinanceNotOpenSemGravar(int status)
        {
            var atual = Arrange(status);
            var editado = TestData.CreateFinanceWithAmount(10m);
            editado.FinanceId = atual.FinanceId;

            var act = () => Service().UpdateFinanceAsync(editado);

            (await act.Should().ThrowAsync<BusinessException>()).Which.Code.Should().Be("finance_not_open");
            _repo.Verify(r => r.UpdateFinanceAsync(It.IsAny<Finance>()), Times.Never);
        }

        [Fact]
        public async Task UpdateFinanceAsync_TituloInexistente_RetornaZero()
        {
            var editado = TestData.CreateFinanceWithAmount(10m);

            var result = await Service().UpdateFinanceAsync(editado);

            result.Should().Be(0);
            _repo.Verify(r => r.UpdateFinanceAsync(It.IsAny<Finance>()), Times.Never);
        }

        [Fact]
        public async Task UpdateFinanceAsync_TituloAberto_Atualiza()
        {
            var atual = Arrange();
            var editado = TestData.CreateFinanceWithAmount(150m);
            editado.FinanceId = atual.FinanceId;
            _repo.Setup(r => r.UpdateFinanceAsync(editado)).ReturnsAsync(1);

            var result = await Service().UpdateFinanceAsync(editado);

            result.Should().Be(1);
        }

        #endregion

        #region Liquidação

        [Theory]
        [InlineData(FinanceStatus.Liquidado)]
        [InlineData(FinanceStatus.LiquidadoParcialmente)]
        public async Task SettleAsync_TituloJaLiquidado_LancaFinanceNotOpenSemGravar(int status)
        {
            var finance = Arrange(status);

            var act = () => Service().SettleAsync(finance.FinanceId, 100m, null);

            (await act.Should().ThrowAsync<BusinessException>()).Which.Code.Should().Be("finance_not_open");
            _repo.Verify(r => r.SettleAsync(It.IsAny<Guid>(), It.IsAny<decimal>(), It.IsAny<DateTime>(), It.IsAny<string?>(), It.IsAny<int>()), Times.Never);
        }

        [Fact]
        public async Task PreviewSettleAsync_ValorParcial_DescreveResidualSemGravar()
        {
            var finance = Arrange(amount: 2000m);

            var preview = await Service().PreviewSettleAsync(finance.FinanceId, 1500m);

            preview.Status.Should().Be(FinanceStatus.LiquidadoParcialmente);
            preview.ValorLiquidado.Should().Be(1500m);
            preview.ValorResidual.Should().Be(500m);
            preview.ReferenciaResidual.Should().Be("Residual de NF 8790");
            preview.Descricao.Should().Be("Liquidar R$ 1.500,00 e gerar residual de R$ 500,00");
            _repo.Verify(r => r.SettleAsync(It.IsAny<Guid>(), It.IsAny<decimal>(), It.IsAny<DateTime>(), It.IsAny<string?>(), It.IsAny<int>()), Times.Never);
            _repo.Verify(r => r.CreateFinanceAsync(It.IsAny<Finance>()), Times.Never);
        }

        [Fact]
        public async Task PreviewSettleAsync_ValorTotal_LiquidaSemResidual()
        {
            var finance = Arrange(amount: 2000m);

            var preview = await Service().PreviewSettleAsync(finance.FinanceId, 2000m);

            preview.Status.Should().Be(FinanceStatus.Liquidado);
            preview.ValorResidual.Should().Be(0m);
            preview.ReferenciaResidual.Should().BeNull();
            preview.Descricao.Should().Be("Liquidar R$ 2.000,00");
        }

        [Theory]
        [InlineData(0)]
        [InlineData(-1)]
        [InlineData(2000.01)]
        public async Task PreviewSettleAsync_ValorInvalido_LancaArgumentExceptionNoCampoSettledAmount(decimal valor)
        {
            var finance = Arrange(amount: 2000m);

            var act = () => Service().PreviewSettleAsync(finance.FinanceId, valor);

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("settledAmount");
        }

        [Fact]
        public async Task PreviewSettleAsync_TituloLiquidado_LancaFinanceNotOpen()
        {
            var finance = Arrange(FinanceStatus.Liquidado);

            var act = () => Service().PreviewSettleAsync(finance.FinanceId, 10m);

            (await act.Should().ThrowAsync<BusinessException>()).Which.Code.Should().Be("finance_not_open");
        }

        [Fact]
        public async Task SettleAsync_Parcial_ResidualUsaMesmaReferenciaDaPrevia()
        {
            var finance = Arrange(amount: 2000m);

            await Service().SettleAsync(finance.FinanceId, 1500m, null);

            _repo.Verify(r => r.CreateFinanceAsync(It.Is<Finance>(f =>
                f.Reference == "Residual de NF 8790" && f.Amount == 500m && f.ParentId == finance.FinanceId)), Times.Once);
        }

        #endregion

        #region Cadeia original ↔ residuais

        [Fact]
        public async Task GetChainAsync_TituloExiste_RetornaCadeia()
        {
            var finance = Arrange();
            var cadeia = new List<Finance> { finance, TestData.CreateFinance() };
            _repo.Setup(r => r.GetChainAsync(finance.FinanceId)).ReturnsAsync(cadeia);

            var result = await Service().GetChainAsync(finance.FinanceId);

            result.Should().HaveCount(2);
        }

        [Fact]
        public async Task GetChainAsync_TituloInexistente_LancaKeyNotFound()
        {
            var act = () => Service().GetChainAsync(Guid.NewGuid());

            await act.Should().ThrowAsync<KeyNotFoundException>();
        }

        #endregion

        #region Exportação (FN2)

        private readonly Mock<FinancePdfReportService> _pdf = new();
        private FinanceExportService Export() => new(_repo.Object, _pdf.Object);

        [Fact]
        public async Task ExportAsync_FormatoInvalido_LancaArgumentExceptionNoCampoFormat()
        {
            var act = () => Export().ExportAsync(new FinanceFilter(), "xlsx");

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("format");
        }

        [Fact]
        public async Task ExportAsync_FiltroInvalido_LancaArgumentException()
        {
            var act = () => Export().ExportAsync(new FinanceFilter { Type = 9 }, "csv");

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("type");
        }

        [Fact]
        public async Task ExportAsync_MaisQueOLimite_LancaExportTooLarge()
        {
            _repo.Setup(r => r.GetFilteredTotalsAsync(It.IsAny<FinanceFilter>(), It.IsAny<DateTime>()))
                .ReturnsAsync(new FinanceSummaryBucket { Count = FinanceExportService.MaxLinhas + 1 });

            var act = () => Export().ExportAsync(new FinanceFilter(), "csv");

            var ex = (await act.Should().ThrowAsync<BusinessException>()).Which;
            ex.Code.Should().Be("export_too_large");
            ex.Extensions["max"].Should().Be(FinanceExportService.MaxLinhas);
        }

        [Fact]
        public async Task ExportAsync_Csv_GeraArquivoCsvComTodosOsTitulos()
        {
            var titulos = new List<Finance> { TestData.CreateFinanceWithAmount(10m), TestData.CreateFinanceWithAmount(20m) };
            _repo.Setup(r => r.GetFilteredTotalsAsync(It.IsAny<FinanceFilter>(), It.IsAny<DateTime>()))
                .ReturnsAsync(new FinanceSummaryBucket { Count = 2, Total = 30m });
            _repo.Setup(r => r.SearchFinanceAsync(It.IsAny<FinanceFilter>(), It.IsAny<DateTime>(), FinanceExportService.MaxLinhas, 0))
                .ReturnsAsync(new PaginatedResult<Finance> { Items = titulos, TotalCount = 2 });

            var file = await Export().ExportAsync(new FinanceFilter { Type = FinanceType.Pagar }, " CSV ");

            file.ContentType.Should().Be("text/csv; charset=utf-8");
            file.FileName.Should().StartWith("Financeiro_").And.EndWith(".csv");
            Encoding.UTF8.GetString(file.Content).Split("\r\n", StringSplitOptions.RemoveEmptyEntries).Should().HaveCount(3);
        }

        [Fact]
        public async Task ExportAsync_Pdf_UsaRelatorioPdf()
        {
            _repo.Setup(r => r.GetFilteredTotalsAsync(It.IsAny<FinanceFilter>(), It.IsAny<DateTime>()))
                .ReturnsAsync(new FinanceSummaryBucket { Count = 0 });
            _repo.Setup(r => r.SearchFinanceAsync(It.IsAny<FinanceFilter>(), It.IsAny<DateTime>(), It.IsAny<int>(), 0))
                .ReturnsAsync(new PaginatedResult<Finance> { Items = new List<Finance>() });
            _pdf.Setup(p => p.Generate(It.IsAny<IEnumerable<Finance>>(), It.IsAny<FinanceFilter>(), It.IsAny<FinanceSummaryBucket>()))
                .Returns(new byte[] { 1, 2, 3 });

            var file = await Export().ExportAsync(new FinanceFilter(), "pdf");

            file.ContentType.Should().Be("application/pdf");
            file.Content.Should().Equal(1, 2, 3);
        }

        [Fact]
        public async Task PreviewExportAsync_PrazoInvalido_LancaArgumentException()
        {
            var act = () => Export().PreviewExportAsync(new FinanceFilter { Prazo = "ontem" });

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("prazo");
        }

        #endregion

        #region CSV

        [Fact]
        public void FinanceCsv_Gerar_UsaPontoEVirgulaVirgulaDecimalEDataBrasileira()
        {
            var f = new Finance
            {
                Reference = "NF 8812", Description = "Malhas Ceará", Amount = 1234.5m, DueDate = new DateTime(2026, 12, 11),
                Type = FinanceType.Pagar, Status = FinanceStatus.Aberto, TitleType = FinanceTitleType.Original
            };

            var linhas = FinanceCsv.Gerar(new[] { f }).Split("\r\n");

            linhas[0].Should().Be("Referência;Descrição;Tipo;Situação;Título;Vencimento;Valor;Valor liquidado;Liquidado em;Observação");
            linhas[1].Should().Be("NF 8812;Malhas Ceará;A pagar;Aberto;Original;11/12/2026;1234,50;;;");
        }

        [Fact]
        public void FinanceCsv_Gerar_EscapaSeparadorAspasEFormulas()
        {
            var f = new Finance
            {
                Reference = "=HYPERLINK(\"x\")", Description = "Aluguel; dezembro \"loja\"", Amount = 10m, DueDate = new DateTime(2026, 12, 1),
                Type = FinanceType.Receber, Status = FinanceStatus.Liquidado, TitleType = FinanceTitleType.Residual,
                SettledAmount = 10m, SettledAt = new DateTime(2026, 12, 2), SettledNote = "pago\nem dinheiro"
            };

            var linha = FinanceCsv.Gerar(new[] { f }).Split("\r\n")[1];

            linha.Should().Be("\"'=HYPERLINK(\"\"x\"\")\";\"Aluguel; dezembro \"\"loja\"\"\";A receber;Liquidado;Residual;01/12/2026;10,00;10,00;02/12/2026;\"pago\nem dinheiro\"");
        }

        [Fact]
        public void FinanceCsv_Bytes_ComecaComBomUtf8ParaOExcel()
        {
            var bytes = FinanceCsv.Bytes(Array.Empty<Finance>());

            bytes.Take(3).Should().Equal(0xEF, 0xBB, 0xBF);
        }

        #endregion
    }
}
