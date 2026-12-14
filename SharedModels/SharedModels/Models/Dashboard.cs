namespace SharedModels;

// ── Etapa 8: Início e Dashboards ─────────────────────────────────────

public static class DashboardPeriodos
{
    public const string Hoje = "hoje";
    public const string Dias7 = "7d";
    public const string Mes = "mes";
    public const string Ano = "ano";
    public static readonly string[] Todos = { Hoje, Dias7, Mes, Ano };
}

public static class DashboardAbas
{
    public const string Geral = "geral";
    public const string Vendas = "vendas";
    public const string Estoque = "estoque";
    public const string Financeiro = "financeiro";
    public static readonly string[] Todas = { Geral, Vendas, Estoque, Financeiro };
}

/// <summary>Uma das 4 abas: 4 indicadores, 1 gráfico de barras e 1 lista curta.</summary>
public class DashboardResult
{
    public string Aba { get; set; } = string.Empty;
    public string Periodo { get; set; } = string.Empty;
    public DateTime From { get; set; }
    public DateTime To { get; set; }
    public DateTime PreviousFrom { get; set; }
    public DateTime PreviousTo { get; set; }
    /// <summary>"vs. ontem", "vs. 7 dias antes", "vs. novembro", "vs. 2025".</summary>
    public string ComparisonLabel { get; set; } = string.Empty;
    public List<DashboardKpi> Kpis { get; set; } = new();
    public DashboardChart Chart { get; set; } = new();
    public DashboardList List { get; set; } = new();
}

public class DashboardKpi
{
    public string Key { get; set; } = string.Empty;
    public string Label { get; set; } = string.Empty;
    public decimal Value { get; set; }
    /// <summary>Já formatado em pt-BR ("R$ 41.885,00", "326").</summary>
    public string ValueText { get; set; } = string.Empty;
    /// <summary>Valor no período anterior; nulo quando o indicador não compara.</summary>
    public decimal? Previous { get; set; }
    /// <summary>Variação % (1 casa) vs. o período anterior; nula se não compara ou se o anterior é zero.</summary>
    public decimal? DeltaPercent { get; set; }
    /// <summary>"up" (subir é bom), "down" (cair é bom) ou nulo.</summary>
    public string? GoodWhen { get; set; }
    /// <summary>Texto no lugar da variação ("2 títulos", "a preço de venda", "pagar > receber").</summary>
    public string? Caption { get; set; }
    /// <summary>"danger", "warning" ou nulo: destaque do card.</summary>
    public string? Tone { get; set; }
}

public class DashboardChart
{
    public string Title { get; set; } = string.Empty;
    /// <summary>"money" ou "count".</summary>
    public string Unit { get; set; } = "money";
    public string? Note { get; set; }
    public List<DashboardBar> Bars { get; set; } = new();
}

public class DashboardBar
{
    public string Label { get; set; } = string.Empty;
    public decimal Value { get; set; }
}

public class DashboardList
{
    public string Title { get; set; } = string.Empty;
    public List<DashboardListItem> Items { get; set; } = new();
}

public class DashboardListItem
{
    public string Title { get; set; } = string.Empty;
    public string? Caption { get; set; }
    public decimal? Value { get; set; }
    public string? ValueText { get; set; }
    /// <summary>"zerado", "baixo" ou nulo.</summary>
    public string? Tag { get; set; }
    /// <summary>Id do registro (produto, funcionário, título) para o app abrir o detalhe.</summary>
    public Guid? Id { get; set; }
}

/// <summary>Tela Início: bloco da loja (quem vê o financeiro) e/ou bloco do vendedor (quem tem funcionário).</summary>
public class InicioResult
{
    /// <summary>"loja" (dono/gerente) ou "vendedor": qual variante o app mostra.</summary>
    public string Tipo { get; set; } = "vendedor";
    public InicioLoja? Loja { get; set; }
    public InicioVendedor? Vendedor { get; set; }
}

public class InicioLoja
{
    public decimal VendasHoje { get; set; }
    public decimal VendasOntemMesmoHorario { get; set; }
    public decimal? DeltaPercent { get; set; }
    /// <summary>Meta diária da loja (Configurações); nula = sem meta.</summary>
    public decimal? Meta { get; set; }
    public int Vendas { get; set; }
    public decimal TicketMedio { get; set; }
    public int Itens { get; set; }
    public decimal AReceberHoje { get; set; }
    public int AReceberHojeCount { get; set; }
    public decimal APagarVencido { get; set; }
    public int APagarVencidoCount { get; set; }
    /// <summary>Dias de atraso do título a pagar mais antigo.</summary>
    public int? APagarVencidoDias { get; set; }
    public List<Sale> UltimasVendas { get; set; } = new();
}

public class InicioVendedor
{
    public Guid EmployeeId { get; set; }
    public string? Nome { get; set; }
    public int VendasHoje { get; set; }
    public decimal TotalHoje { get; set; }
    /// <summary>Meta diária do vendedor (cadastro do funcionário); nula = sem meta.</summary>
    public decimal? Meta { get; set; }
    public decimal VendasMes { get; set; }
    public decimal ComissaoTaxa { get; set; }
    /// <summary>Prévia: vendas finalizadas do mês × taxa do funcionário.</summary>
    public decimal ComissaoPrevia { get; set; }
    public List<Sale> VendasAbertas { get; set; } = new();
    public List<DashboardListItem> AcabandoNoEstoque { get; set; } = new();
}

// Linhas agregadas que o repositório devolve

public class DashSalesTotals
{
    public int Count { get; set; }
    public decimal Total { get; set; }
    public int Itens { get; set; }
    public decimal Descontos { get; set; }
    public int Canceladas { get; set; }
}

public class DashPoint
{
    public DateTime Quando { get; set; }
    public decimal Valor { get; set; }
    public int Quantidade { get; set; }
}

public class DashRanking
{
    public Guid? Id { get; set; }
    public string Nome { get; set; } = string.Empty;
    public int Quantidade { get; set; }
    public decimal Total { get; set; }
    public int Estoque { get; set; }
}

public class DashStock
{
    public int Produtos { get; set; }
    /// <summary>Produtos com estoque mínimo próprio (o resto usa o padrão da loja).</summary>
    public int ComMinimoProprio { get; set; }
    public int Categorias { get; set; }
    public int Zerados { get; set; }
    public int Baixos { get; set; }
    public decimal ValorEmEstoque { get; set; }
}

public class DashFinanceTotals
{
    public decimal Recebido { get; set; }
    public decimal Pago { get; set; }
}

public class DashOpenTotals
{
    public int ReceberCount { get; set; }
    public decimal Receber { get; set; }
    public int PagarCount { get; set; }
    public decimal Pagar { get; set; }
    /// <summary>Vencimento mais antigo entre os títulos considerados.</summary>
    public DateTime? MaisAntigo { get; set; }
}
