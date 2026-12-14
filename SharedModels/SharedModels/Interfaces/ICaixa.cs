namespace SharedModels.Interfaces;

public interface ICaixaRepository
{
    Task<PaginatedResult<Caixa>> SearchAsync(CaixaFilter filter, int limit, int offset);
    Task<CaixaListSummary> GetListSummaryAsync(CaixaFilter filter);
    Task<PaginatedResult<Caixa>> GetAllAsync(int limit, int offset);
    Task<Caixa?> GetByIdAsync(Guid id);
    Task<Caixa?> GetCaixaAbertoAsync();
    Task<Guid> CreateAsync(Caixa caixa);
    Task<int> FecharAsync(Guid id, decimal valorFechamento, decimal totalVendas, decimal totalSangrias, decimal totalSuprimentos, decimal? valorFaltante, decimal? valorSobra, string? observacao);
    Task<int> AddMovimentacaoAsync(MovimentacaoCaixa mov);
    Task<IEnumerable<Sale>> GetVendasByCaixaAsync(Guid caixaId);
    Task<IEnumerable<MovimentacaoCaixa>> GetMovimentacoesByCaixaAsync(Guid caixaId);

    /// <summary>Dinheiro que entrou na gaveta pelas vendas finalizadas do caixa: pagamentos em dinheiro menos o troco.</summary>
    Task<decimal> GetTotalDinheiroLiquidoByCaixaAsync(Guid caixaId);

    /// <summary>Totais por forma de pagamento das vendas finalizadas do caixa.</summary>
    Task<IEnumerable<CaixaTotalFormaPagamento>> GetTotaisPorFormaPagamentoAsync(Guid caixaId);
}

public interface ICaixaService
{
    Task<PaginatedResult<Caixa>> GetAllAsync(int limit, int offset);
    Task<Caixa?> GetByIdAsync(Guid id);
    Task<Caixa?> GetCaixaAbertoAsync();
    Task<Caixa> AbrirCaixaAsync(decimal valorAbertura);
    Task FecharCaixaAsync(Guid id, decimal valorFechamento, string? observacao = null);
    Task AddMovimentacaoAsync(Guid caixaId, int tipo, string? descricao, decimal valor);
    Task<byte[]> GerarRelatorioPdfAsync(Guid caixaId);
}
