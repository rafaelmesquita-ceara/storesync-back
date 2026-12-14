namespace SharedModels;

public static class StockMovementType
{
    public const int Entrada = 1;
    public const int Saida = 2;
    public const int Definir = 3;
    public const int Venda = 4;
    public const int CancelamentoVenda = 5;
    public const int EstoqueInicial = 6;
    public const int EdicaoCadastro = 7;
}

/// <summary>Linha do histórico de estoque do produto (stock_movement).</summary>
public class StockMovement
{
    public Guid MovementId { get; set; }
    public Guid ProductId { get; set; }
    public int Type { get; set; }
    /// <summary>Variação com sinal (+ entrou, − saiu).</summary>
    public int Quantity { get; set; }
    /// <summary>Nulo nos movimentos de vendas anteriores ao histórico (migration 013).</summary>
    public int? StockBefore { get; set; }
    public int? StockAfter { get; set; }
    public string? Reason { get; set; }
    public string? Note { get; set; }
    public Guid? SaleId { get; set; }
    public string? SaleReference { get; set; }
    public Guid? UserId { get; set; }
    public string? UserLogin { get; set; }
    public DateTime CreatedAt { get; set; }

    public string TypeLabel => Type switch
    {
        StockMovementType.Entrada => "Entrada",
        StockMovementType.Saida => "Saída",
        StockMovementType.Definir => "Ajuste",
        StockMovementType.Venda => "Venda",
        StockMovementType.CancelamentoVenda => "Cancelamento de venda",
        StockMovementType.EstoqueInicial => "Estoque inicial",
        StockMovementType.EdicaoCadastro => "Edição do cadastro",
        _ => "Movimento"
    };
}

public static class StockAdjustmentKind
{
    public const string Entrada = "entrada";
    public const string Saida = "saida";
    public const string Definir = "definir";
    public static readonly string[] Todos = { Entrada, Saida, Definir };
}

/// <summary>Ajuste rápido: entrada/saída somam ou tiram Quantidade; definir troca o total por Quantidade.</summary>
public class StockAdjustmentRequest
{
    public string? Tipo { get; set; }
    public int Quantidade { get; set; }
    /// <summary>Obrigatório (ex.: Compra, Devolução, Perda, Uso interno, Contagem, Outro).</summary>
    public string? Motivo { get; set; }
    public string? Observacao { get; set; }
}

/// <summary>Vendas do produto num período (detalhe do produto).</summary>
public class ProductSalesSummary
{
    public int Dias { get; set; }
    public int Quantidade { get; set; }
    public decimal Total { get; set; }
}

/// <summary>Resposta do "já existe?" usado nos formulários enquanto a pessoa digita.</summary>
public class DuplicateCheck
{
    public bool Exists { get; set; }
    public Guid? Id { get; set; }
    public string? Name { get; set; }
    public string? Reference { get; set; }

    public static DuplicateCheck None => new();
}

/// <summary>Resumo de compras do cliente (vendas finalizadas).</summary>
public class ClientSummary
{
    public decimal TotalComprado { get; set; }
    public int Compras { get; set; }
    public decimal TicketMedio { get; set; }
    public DateTime? UltimaCompra { get; set; }
    /// <summary>Sempre nulo por enquanto: o financeiro não tem vínculo com cliente (decisão K6 pendente).</summary>
    public decimal? AReceber { get; set; }
}

/// <summary>O que impede excluir um funcionário.</summary>
public class EmployeeDependencies
{
    public int SalesCount { get; set; }
    public int CommissionsCount { get; set; }
    public Guid? UserId { get; set; }
    public string? UserLogin { get; set; }
}
