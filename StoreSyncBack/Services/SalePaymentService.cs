using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    public class SalePaymentService : ISalePaymentService
    {
        private readonly ISalePaymentRepository _repo;
        private readonly ISaleRepository _saleRepo;
        private readonly IPaymentMethodRepository _pmRepo;

        public SalePaymentService(
            ISalePaymentRepository repo,
            ISaleRepository saleRepo,
            IPaymentMethodRepository pmRepo)
        {
            _repo = repo;
            _saleRepo = saleRepo;
            _pmRepo = pmRepo;
        }

        public Task<PaginatedResult<SalePayment>> GetAllSalePaymentsAsync(int limit = 50, int offset = 0)
        {
            return _repo.GetAllSalePaymentsAsync(limit, offset);
        }

        public Task<IEnumerable<SalePayment>> GetBySaleIdAsync(Guid saleId)
        {
            return _repo.GetBySaleIdAsync(saleId);
        }

        public async Task<int> AddPaymentAsync(SalePayment payment)
        {
            if (payment.Amount <= 0)
                throw new ArgumentException("O valor do pagamento deve ser maior que zero.", nameof(payment.Amount));

            var sale = await _saleRepo.GetSaleByIdAsync(payment.SaleId);
            if (sale == null)
                throw new ArgumentException("Venda não encontrada.");

            if (sale.Status != SaleStatus.Aberta)
                throw new InvalidOperationException("Pagamentos só podem ser adicionados a vendas em aberto.");

            var pm = await _pmRepo.GetByIdAsync(payment.PaymentMethodId);
            if (pm == null)
                throw new ArgumentException("Forma de pagamento não encontrada.");

            if (pm.Status != PaymentMethodStatus.Ativo)
                throw new BusinessException("payment_method_inactive",
                    $"A forma de pagamento {pm.Name} está desativada.", field: "PaymentMethodId");

            if (pm.Type == PaymentMethodType.Cash || pm.Type == PaymentMethodType.Pix)
            {
                payment.Installments = 1;
                payment.SurchargeApplied = false;
                payment.SurchargeAmount = 0;
            }

            var taxa = payment.SurchargeApplied && payment.SurchargeAmount > 0 ? payment.SurchargeAmount : 0m;

            // Só dinheiro gera troco: os demais meios não podem passar do que falta pagar (com a taxa repassada, se houver).
            if (pm.Type != PaymentMethodType.Cash)
            {
                var jaPago = await _repo.GetTotalPaidBySaleIdAsync(sale.SaleId);
                var restante = Math.Max(0m, sale.TotalAmount + taxa - jaPago);
                if (payment.Amount > restante)
                    throw new BusinessException("change_without_cash",
                            $"{pm.TypeLabel} não pode passar do valor restante ({Formatacao.Reais(restante)}). Só pagamento em dinheiro gera troco.",
                            field: "Amount")
                        .With("remaining", restante);
            }

            if (taxa > 0)
            {
                // A taxa repassada vira acréscimo e entra no total (total = itens − desconto + acréscimo).
                sale.Addition += taxa;
                sale.TotalAmount += taxa;
                await _saleRepo.UpdateSaleAsync(sale);
            }

            await _repo.CreateAsync(payment);
            return 1;
        }

        public async Task<int> RemovePaymentAsync(Guid salePaymentId)
        {
            var payment = await _repo.GetByIdAsync(salePaymentId);
            if (payment == null)
                throw new ArgumentException("Pagamento não encontrado.");

            var sale = await _saleRepo.GetSaleByIdAsync(payment.SaleId);
            if (sale == null)
                throw new ArgumentException("Venda não encontrada.");

            if (sale.Status != SaleStatus.Aberta)
                throw new InvalidOperationException("Pagamentos só podem ser removidos de vendas em aberto.");

            if (payment.SurchargeApplied && payment.SurchargeAmount > 0)
            {
                var retirar = Math.Min(sale.Addition, payment.SurchargeAmount);
                sale.Addition -= retirar;
                sale.TotalAmount -= retirar;
                await _saleRepo.UpdateSaleAsync(sale);
            }

            return await _repo.DeleteAsync(salePaymentId);
        }
    }
}
