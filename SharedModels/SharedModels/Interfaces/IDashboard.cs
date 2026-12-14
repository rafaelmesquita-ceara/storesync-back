namespace SharedModels.Interfaces;

// Só backend: agregações do Início e dos Dashboards. Intervalos [from, to).

public interface IDashboardRepository
{
    /// <summary>Vendas finalizadas (count, total, itens, descontos) e canceladas no intervalo; employeeId opcional.</summary>
    Task<DashSalesTotals> GetSalesTotalsAsync(DateTime from, DateTime to, Guid? employeeId = null);
    /// <summary>Faturamento e nº de vendas finalizadas agrupados por hora ("hour") ou dia ("day").</summary>
    Task<IEnumerable<DashPoint>> GetSalesSeriesAsync(DateTime from, DateTime to, string granularidade);
    Task<IEnumerable<DashRanking>> GetTopProductsAsync(DateTime from, DateTime to, int limit);
    Task<DashRanking?> GetTopEmployeeAsync(DateTime from, DateTime to);
    /// <summary>Total recebido por forma de pagamento nas vendas finalizadas (Nome = forma).</summary>
    Task<IEnumerable<DashRanking>> GetPaymentShareAsync(DateTime from, DateTime to);
    Task<DashStock> GetStockAsync(int limiteBaixo);
    /// <summary>Unidades vendidas por categoria (Nome = categoria; "Sem categoria" quando nula).</summary>
    Task<IEnumerable<DashRanking>> GetUnitsByCategoryAsync(DateTime from, DateTime to);
    /// <summary>Zerados e baixos, mais vendidos no intervalo primeiro (Estoque = saldo, Quantidade = vendidos).</summary>
    Task<IEnumerable<DashRanking>> GetRestockAsync(int limiteBaixo, DateTime from, DateTime to, int limit);
    /// <summary>Liquidado no intervalo (pela data de liquidação): recebido e pago.</summary>
    Task<DashFinanceTotals> GetSettledAsync(DateTime from, DateTime to);
    /// <summary>Saldo liquidado (recebido − pago) por hora ou dia.</summary>
    Task<IEnumerable<DashPoint>> GetSettledSeriesAsync(DateTime from, DateTime to, string granularidade);
    /// <summary>Títulos abertos com vencimento em [dueFrom, dueTo); null = sem limite naquele lado.</summary>
    Task<DashOpenTotals> GetOpenAsync(DateTime? dueFrom, DateTime? dueTo);
    /// <summary>Próximos títulos abertos a vencer a partir de hoje (Nome = referência/descrição, Total = valor).</summary>
    Task<IEnumerable<Finance>> GetUpcomingAsync(DateTime today, int limit);
}

public interface IDashboardService
{
    Task<DashboardResult> GetAbaAsync(string? aba, string? periodo, UserAccess acesso);
    Task<InicioResult> GetInicioAsync(Guid userId, UserAccess acesso);
}
