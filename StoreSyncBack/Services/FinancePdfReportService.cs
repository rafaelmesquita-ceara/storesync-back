using QuestPDF.Fluent;
using QuestPDF.Helpers;
using QuestPDF.Infrastructure;
using SharedModels;

namespace StoreSyncBack.Services;

/// <summary>Relatório do financeiro em PDF (exportação do app).</summary>
public class FinancePdfReportService
{
    public FinancePdfReportService()
    {
        QuestPDF.Settings.License = LicenseType.Community;
    }

    public virtual byte[] Generate(IEnumerable<Finance> titulos, FinanceFilter filtro, FinanceSummaryBucket totais)
    {
        var lista = titulos.ToList();

        return Document.Create(container =>
        {
            container.Page(page =>
            {
                page.Size(PageSizes.A4.Landscape());
                page.Margin(1.5f, Unit.Centimetre);
                page.PageColor(Colors.White);
                page.DefaultTextStyle(x => x.FontSize(9));

                page.Header().Element(c => Cabecalho(c, filtro, totais));
                page.Content().Element(c => Tabela(c, lista));
                page.Footer().AlignCenter().Text(x =>
                {
                    x.CurrentPageNumber();
                    x.Span(" / ");
                    x.TotalPages();
                });
            });
        }).GeneratePdf();
    }

    private static void Cabecalho(IContainer container, FinanceFilter filtro, FinanceSummaryBucket totais)
    {
        container.Row(row =>
        {
            row.RelativeItem().Column(column =>
            {
                column.Item().Text("StoreSync").FontSize(18).SemiBold().FontColor(Colors.Blue.Darken2);
                column.Item().Text("Relatório financeiro").FontSize(13).SemiBold();
                column.Item().Text(DescreverFiltro(filtro)).FontSize(9).FontColor(Colors.Grey.Darken1);
                column.Item().Text($"{totais.Count} títulos · total {Formatacao.Reais(totais.Total)}").FontSize(9).SemiBold();
            });

            row.ConstantItem(110).AlignRight().Text($"Emitido em:\n{BrazilDateTime.Now:dd/MM/yyyy HH:mm}").FontSize(8).FontColor(Colors.Grey.Medium);
        });
    }

    private static void Tabela(IContainer container, List<Finance> titulos)
    {
        container.PaddingVertical(0.6f, Unit.Centimetre).Table(table =>
        {
            table.ColumnsDefinition(columns =>
            {
                columns.RelativeColumn(1.6f); // Referência
                columns.RelativeColumn(3);    // Descrição
                columns.RelativeColumn(1.1f); // Tipo
                columns.RelativeColumn(1.6f); // Situação
                columns.RelativeColumn(1.1f); // Vencimento
                columns.RelativeColumn(1.3f); // Valor
                columns.RelativeColumn(1.3f); // Liquidado
            });

            table.Header(header =>
            {
                foreach (var titulo in new[] { "Referência", "Descrição", "Tipo", "Situação", "Vencimento" })
                    header.Cell().Element(CabecalhoCelula).Text(titulo);
                header.Cell().Element(CabecalhoCelula).AlignRight().Text("Valor (R$)");
                header.Cell().Element(CabecalhoCelula).AlignRight().Text("Liquidado (R$)");
            });

            foreach (var f in titulos)
            {
                var referencia = f.TitleType == FinanceTitleType.Residual ? $"{f.Reference} (residual)" : f.Reference;
                table.Cell().Element(Celula).Text(referencia ?? "");
                table.Cell().Element(Celula).Text(f.Description ?? "");
                table.Cell().Element(Celula).Text(f.Type == FinanceType.Receber ? "A receber" : "A pagar");
                table.Cell().Element(Celula).Text(FinanceCsv.Situacao(f.Status));
                table.Cell().Element(Celula).Text(f.DueDate.ToString("dd/MM/yyyy"));
                table.Cell().Element(Celula).AlignRight().Text(f.Amount.ToString("N2", Formatacao.Cultura));
                table.Cell().Element(Celula).AlignRight().Text(f.SettledAmount?.ToString("N2", Formatacao.Cultura) ?? "");
            }

            if (titulos.Count == 0)
                table.Cell().ColumnSpan(7).PaddingVertical(8).AlignCenter().Text("Nenhum título com esse filtro.").FontColor(Colors.Grey.Medium);
        });

        static IContainer CabecalhoCelula(IContainer c) =>
            c.DefaultTextStyle(x => x.SemiBold()).PaddingVertical(4).BorderBottom(1).BorderColor(Colors.Black);

        static IContainer Celula(IContainer c) =>
            c.BorderBottom(1).BorderColor(Colors.Grey.Lighten2).PaddingVertical(3).PaddingRight(4);
    }

    private static string DescreverFiltro(FinanceFilter filtro)
    {
        var partes = new List<string>
        {
            filtro.Type switch
            {
                FinanceType.Pagar => "A pagar",
                FinanceType.Receber => "A receber",
                _ => "Pagar e receber"
            }
        };

        if (filtro.From.HasValue || filtro.To.HasValue)
            partes.Add($"vencimento {filtro.From?.ToString("dd/MM/yyyy") ?? "…"} a {filtro.To?.ToString("dd/MM/yyyy") ?? "…"}");

        if (filtro.Status is { Count: > 0 })
            partes.Add(string.Join(", ", filtro.Status.Distinct().Select(FinanceCsv.Situacao)));

        if (!string.IsNullOrWhiteSpace(filtro.Search))
            partes.Add($"busca “{filtro.Search}”");

        return string.Join(" · ", partes);
    }
}
