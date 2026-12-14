namespace SharedModels.Interfaces;

public interface IFinanceRepository
{
    /// <summary>Original e todos os residuais ligados a ele (em qualquer ponto da cadeia), do mais antigo ao mais novo.</summary>
    Task<IEnumerable<Finance>> GetChainAsync(Guid financeId);
    Task<FinanceSummaryBucket> GetFilteredTotalsAsync(FinanceFilter filter, DateTime today);
    Task<PaginatedResult<Finance>> SearchFinanceAsync(FinanceFilter filter, DateTime today, int limit, int offset);
    Task<FinanceSummary> GetFinanceSummaryAsync(int? type, DateTime today);
    Task<PaginatedResult<Finance>> GetAllFinanceAsync(int limit = 50, int offset = 0);
    Task<PaginatedResult<Finance>> GetAllByTypeAsync(int type, int limit = 50, int offset = 0);
    Task<Finance?> GetFinanceByIdAsync(Guid financeId);
    Task<Finance?> GetResidualByParentIdAsync(Guid parentId);
    Task<int> CreateFinanceAsync(Finance finance);
    Task<int> UpdateFinanceAsync(Finance finance);
    Task<int> DeleteFinanceAsync(Guid financeId);
    Task<int> SettleAsync(Guid financeId, decimal settledAmount, DateTime settledAt, string? settledNote, int status);
    Task<int> CancelSettlementAsync(Guid financeId);
}

public interface IFinanceService
{
    Task<PaginatedResult<Finance>> GetAllFinanceAsync(int limit = 50, int offset = 0);
    Task<PaginatedResult<Finance>> GetAllByTypeAsync(int type, int limit = 50, int offset = 0);
    Task<Finance?> GetFinanceByIdAsync(Guid financeId);
    Task<int> CreateFinanceAsync(Finance finance);
    Task<int> UpdateFinanceAsync(Finance finance);
    Task<int> DeleteFinanceAsync(Guid financeId);
    Task SettleAsync(Guid financeId, decimal settledAmount, string? note);
    Task CancelSettlementAsync(Guid financeId);
}
