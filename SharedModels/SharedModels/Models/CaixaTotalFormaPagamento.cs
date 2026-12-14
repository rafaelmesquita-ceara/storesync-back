namespace SharedModels;

/// <summary>Quanto entrou por forma de pagamento nas vendas finalizadas de um caixa (conferência de Pix e cartões).</summary>
public class CaixaTotalFormaPagamento
{
    public Guid PaymentMethodId { get; set; }
    public string Name { get; set; } = string.Empty;
    public int Type { get; set; }
    public decimal Total { get; set; }
    public int Quantidade { get; set; }
}
