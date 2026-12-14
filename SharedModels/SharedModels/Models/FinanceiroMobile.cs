namespace SharedModels;

/// <summary>Prévia da liquidação: o que vai acontecer antes de confirmar (texto pronto para o botão).</summary>
public class SettlePreview
{
    /// <summary>Status que o título terá: Liquidado ou LiquidadoParcialmente.</summary>
    public int Status { get; set; }
    public decimal ValorLiquidado { get; set; }
    public decimal ValorResidual { get; set; }
    /// <summary>Referência que o residual vai receber (nulo se liquidar tudo).</summary>
    public string? ReferenciaResidual { get; set; }
    /// <summary>Ex.: "Liquidar R$ 1.500,00 e gerar residual de R$ 500,00".</summary>
    public string Descricao { get; set; } = string.Empty;
}

public static class FinanceExportFormat
{
    public const string Csv = "csv";
    public const string Pdf = "pdf";
    public static readonly string[] Todos = { Csv, Pdf };
}

/// <summary>Arquivo gerado pela exportação.</summary>
public class ExportFile
{
    public byte[] Content { get; set; } = Array.Empty<byte>();
    public string ContentType { get; set; } = "application/octet-stream";
    public string FileName { get; set; } = "export";
}
