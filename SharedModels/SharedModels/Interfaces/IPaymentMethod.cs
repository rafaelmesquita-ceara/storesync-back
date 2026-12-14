namespace SharedModels.Interfaces;

public interface IPaymentMethodRepository
{
    /// <summary>Ordenadas pela posição no PDV. Por padrão só as ativas.</summary>
    Task<IEnumerable<PaymentMethod>> GetAllAsync(bool includeInactive = false);
    Task<PaymentMethod?> GetByIdAsync(Guid id);
    Task<Guid> CreateAsync(PaymentMethod pm);
    Task<int> UpdateAsync(PaymentMethod pm);
    Task<int> DeleteAsync(Guid id);
    Task<bool> IsUsedInSalesAsync(Guid id);
    Task<IEnumerable<PaymentMethodRate>> GetRatesByMethodIdAsync(Guid methodId);
    Task<Guid> AddRateAsync(PaymentMethodRate rate);
    Task<int> DeleteRateAsync(Guid rateId);

    /// <summary>Grava a posição de cada forma conforme a ordem da lista.</summary>
    Task UpdateSortOrderAsync(IReadOnlyList<Guid> orderedIds);
}

public interface IPaymentMethodService
{
    Task<IEnumerable<PaymentMethod>> GetAllAsync(bool includeInactive = false);
    Task<PaymentMethod?> GetByIdAsync(Guid id);
    Task<int> CreateAsync(PaymentMethod pm);
    Task<int> UpdateAsync(PaymentMethod pm);
    Task<int> DeleteAsync(Guid id);
    Task<int> AddRateAsync(Guid methodId, PaymentMethodRate rate);
    Task<int> DeleteRateAsync(Guid methodId, Guid rateId);

    /// <summary>Define a ordem no PDV. A lista precisa ter todas as formas, sem repetição.</summary>
    Task ReorderAsync(IReadOnlyList<Guid> orderedIds);
}
