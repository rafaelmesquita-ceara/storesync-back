using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    public class PaymentMethodService : IPaymentMethodService
    {
        private readonly IPaymentMethodRepository _repo;

        public PaymentMethodService(IPaymentMethodRepository repo)
        {
            _repo = repo;
        }

        public Task<IEnumerable<PaymentMethod>> GetAllAsync(bool includeInactive = false)
        {
            return _repo.GetAllAsync(includeInactive);
        }

        public Task<PaymentMethod?> GetByIdAsync(Guid id)
        {
            return _repo.GetByIdAsync(id);
        }

        public async Task<int> CreateAsync(PaymentMethod pm)
        {
            if (string.IsNullOrWhiteSpace(pm.Name))
                throw new ArgumentException("O nome da forma de pagamento é obrigatório.", nameof(pm.Name));

            if (pm.Type < 1 || pm.Type > 4)
                throw new ArgumentException("Tipo de forma de pagamento inválido. Use: 1=Dinheiro, 2=Débito, 3=Crédito, 4=Pix.", nameof(pm.Type));

            if (pm.Rates != null && pm.Rates.Count > 0 &&
                (pm.Type == PaymentMethodType.Cash || pm.Type == PaymentMethodType.Pix))
            {
                throw new InvalidOperationException("Formas de pagamento do tipo Dinheiro e Pix não permitem taxas.");
            }

            await _repo.CreateAsync(pm);

            if (pm.Rates != null)
            {
                foreach (var rate in pm.Rates)
                {
                    rate.PaymentMethodId = pm.PaymentMethodId;
                    await _repo.AddRateAsync(rate);
                }
            }

            return 1;
        }

        public async Task<int> UpdateAsync(PaymentMethod pm)
        {
            var existing = await _repo.GetByIdAsync(pm.PaymentMethodId);
            if (existing == null)
                throw new ArgumentException("Forma de pagamento não encontrada.");

            if (pm.Status != PaymentMethodStatus.Ativo && pm.Status != PaymentMethodStatus.Inativo)
                throw new ArgumentException("Status inválido. Use 1 (ativa) ou 0 (inativa).", nameof(pm.Status));

            if ((pm.Type == PaymentMethodType.Cash || pm.Type == PaymentMethodType.Pix) &&
                existing.Rates != null && existing.Rates.Count > 0)
            {
                throw new InvalidOperationException("Não é possível alterar para tipo Dinheiro ou Pix enquanto existirem taxas cadastradas. Remova as taxas primeiro.");
            }

            return await _repo.UpdateAsync(pm);
        }

        public async Task<int> DeleteAsync(Guid id)
        {
            var inUse = await _repo.IsUsedInSalesAsync(id);
            if (inUse)
                throw new BusinessException("payment_method_in_use",
                    "Esta forma de pagamento já foi usada em vendas e não pode ser excluída. Desative-a para tirá-la do PDV.");

            return await _repo.DeleteAsync(id);
        }

        public async Task<int> AddRateAsync(Guid methodId, PaymentMethodRate rate)
        {
            var pm = await _repo.GetByIdAsync(methodId);
            if (pm == null)
                throw new ArgumentException("Forma de pagamento não encontrada.");

            if (pm.Type == PaymentMethodType.Cash || pm.Type == PaymentMethodType.Pix)
                throw new InvalidOperationException("Formas de pagamento do tipo Dinheiro e Pix não permitem taxas.");

            if (rate.Installments < 1)
                throw new ArgumentException("O número de parcelas deve ser maior ou igual a 1.", nameof(rate.Installments));

            if (rate.RatePercentage < 0)
                throw new ArgumentException("A taxa percentual não pode ser negativa.", nameof(rate.RatePercentage));

            var existingRates = pm.Rates ?? new List<PaymentMethodRate>();
            if (existingRates.Any(r => r.Installments == rate.Installments))
                throw new InvalidOperationException($"Já existe uma taxa cadastrada para {rate.Installments} parcela(s) nesta forma de pagamento.");

            rate.PaymentMethodId = methodId;
            await _repo.AddRateAsync(rate);
            return 1;
        }

        public async Task<int> DeleteRateAsync(Guid methodId, Guid rateId)
        {
            return await _repo.DeleteRateAsync(rateId);
        }

        public async Task ReorderAsync(IReadOnlyList<Guid> orderedIds)
        {
            if (orderedIds == null || orderedIds.Count == 0)
                throw new ArgumentException("Informe a ordem das formas de pagamento.", nameof(orderedIds));

            if (orderedIds.Distinct().Count() != orderedIds.Count)
                throw new ArgumentException("A ordem tem formas de pagamento repetidas.", nameof(orderedIds));

            // Exige a lista completa (ativas e inativas) para não deixar posições ambíguas.
            var todas = (await _repo.GetAllAsync(includeInactive: true)).Select(p => p.PaymentMethodId).ToHashSet();
            if (!todas.SetEquals(orderedIds))
                throw new ArgumentException("Envie todas as formas de pagamento cadastradas, cada uma uma vez.", nameof(orderedIds));

            await _repo.UpdateSortOrderAsync(orderedIds);
        }
    }
}
