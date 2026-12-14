using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    /// <summary>Exportação do financeiro (CSV ou PDF) com o mesmo filtro da lista.</summary>
    public class FinanceExportService : IFinanceExportService
    {
        public const int MaxLinhas = 10_000;

        private readonly IFinanceRepository _repo;
        private readonly FinancePdfReportService _pdf;

        public FinanceExportService(IFinanceRepository repo, FinancePdfReportService pdf)
        {
            _repo = repo;
            _pdf = pdf;
        }

        public Task<FinanceSummaryBucket> PreviewExportAsync(FinanceFilter filter)
        {
            FinanceService.NormalizarFiltro(filter);
            return _repo.GetFilteredTotalsAsync(filter, BrazilDateTime.Now.Date);
        }

        public async Task<ExportFile> ExportAsync(FinanceFilter filter, string? format)
        {
            var formato = FiltroValidacao.Opcao(format, FinanceExportFormat.Todos, "format")
                ?? throw new ArgumentException("Informe o formato: csv ou pdf.", "format");

            var totais = await PreviewExportAsync(filter);
            if (totais.Count > MaxLinhas)
                throw new BusinessException("export_too_large",
                        $"São {totais.Count} títulos; o limite é {MaxLinhas}. Diminua o período ou use mais filtros.")
                    .With("count", totais.Count)
                    .With("max", MaxLinhas);

            var titulos = (await _repo.SearchFinanceAsync(filter, BrazilDateTime.Now.Date, MaxLinhas, 0)).Items.ToList();
            var nome = $"Financeiro_{BrazilDateTime.Now:yyyyMMdd_HHmm}";

            return formato == FinanceExportFormat.Pdf
                ? new ExportFile { Content = _pdf.Generate(titulos, filter, totais), ContentType = "application/pdf", FileName = nome + ".pdf" }
                : new ExportFile { Content = FinanceCsv.Bytes(titulos), ContentType = "text/csv; charset=utf-8", FileName = nome + ".csv" };
        }
    }
}
