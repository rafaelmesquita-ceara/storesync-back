using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    public class SaleService : ISaleService, ISaleQueryService
    {
        private readonly ISaleRepository _repo;
        private readonly ISalePaymentRepository _salePaymentRepo;
        private readonly ICaixaRepository _caixaRepo;
        private readonly IClientRepository _clientRepo;

        public SaleService(ISaleRepository repo, ISalePaymentRepository salePaymentRepo, ICaixaRepository caixaRepo, IClientRepository clientRepo)
        {
            _repo = repo;
            _salePaymentRepo = salePaymentRepo;
            _caixaRepo = caixaRepo;
            _clientRepo = clientRepo;
        }

        public Task<PaginatedResult<Sale>> GetAllSalesAsync(int limit = 50, int offset = 0)
        {
            return _repo.GetAllSalesAsync(limit, offset);
        }

        public Task<PaginatedResult<Sale>> SearchSalesAsync(SaleFilter filter, int limit = 50, int offset = 0)
        {
            NormalizarFiltro(filter);
            return _repo.SearchSalesAsync(filter, limit, offset);
        }

        public Task<SaleSummary> GetSalesSummaryAsync(SaleFilter filter)
        {
            NormalizarFiltro(filter);
            return _repo.GetSalesSummaryAsync(filter);
        }

        private static void NormalizarFiltro(SaleFilter filter)
        {
            filter.Search = FiltroValidacao.Busca(filter.Search);
            FiltroValidacao.Periodo(filter.From, filter.To);
            FiltroValidacao.Status(filter.Status, "status", SaleStatus.Aberta, SaleStatus.Finalizada, SaleStatus.Cancelada);
            filter.Sort = FiltroValidacao.Opcao(filter.Sort, SaleFilter.Sorts, "sort");
        }

        public Task<Sale?> GetSaleByIdAsync(Guid saleId)
        {
            return _repo.GetSaleByIdAsync(saleId);
        }

        public async Task<int> CreateSaleAsync(Sale sale)
        {
            if (sale == null)
                throw new ArgumentNullException(nameof(sale));

            if (sale.EmployeeId == Guid.Empty)
                throw new ArgumentException("EmployeeId é obrigatório.", nameof(sale.EmployeeId));

            if (sale.ClientId.HasValue)
                await ValidarClienteAsync(sale.ClientId.Value);

            var caixaAberto = await _caixaRepo.GetCaixaAbertoAsync();
            if (caixaAberto == null)
                throw new InvalidOperationException("Nenhum caixa aberto. Abra um caixa antes de iniciar uma venda.");

            sale.CaixaId = caixaAberto.CaixaId;
            sale.TotalAmount = 0;
            sale.Status = SaleStatus.Aberta;

            await _repo.CreateSaleAsync(sale);
            return 1;
        }

        public async Task<int> UpdateSaleAsync(Sale sale)
        {
            if (sale == null)
                throw new ArgumentNullException(nameof(sale));

            if (sale.SaleId == Guid.Empty)
                throw new ArgumentException("SaleId inválido.", nameof(sale.SaleId));

            var existing = await _repo.GetSaleByIdAsync(sale.SaleId);
            if (existing == null)
                throw new ArgumentException("Venda não encontrada.");
            if (existing.Status != SaleStatus.Aberta)
                throw new InvalidOperationException("Apenas vendas em aberto podem ser editadas.");

            // Só valida quando o cliente muda: se ele foi bloqueado depois, a venda já aberta pode seguir.
            if (sale.ClientId.HasValue && sale.ClientId != existing.ClientId)
                await ValidarClienteAsync(sale.ClientId.Value);

            return await _repo.UpdateSaleAsync(sale);
        }

        /// <summary>
        /// Cliente Bloqueado não entra em venda nova. Inativo pode (só deixa de aparecer nas buscas do PDV).
        /// </summary>
        private async Task ValidarClienteAsync(Guid clientId)
        {
            var client = await _clientRepo.GetClientByIdAsync(clientId)
                ?? throw new ArgumentException("Cliente não encontrado.", "ClientId");

            if (client.Status == ClientStatus.Bloqueado)
                throw new BusinessException("client_blocked",
                        $"O cliente {client.Name} está bloqueado e não pode ser vinculado a vendas.", field: "ClientId")
                    .With("clientId", client.ClientId);
        }

        public async Task<int> FinalizeSaleAsync(Guid saleId)
        {
            if (saleId == Guid.Empty)
                throw new ArgumentException("SaleId inválido.", nameof(saleId));

            var sale = await _repo.GetSaleByIdAsync(saleId);
            if (sale == null)
                throw new ArgumentException("Venda não encontrada.");

            // Repetição do mesmo pedido (resposta perdida na rede): a venda já está finalizada, então deu certo.
            if (sale.Status == SaleStatus.Finalizada)
                return 1;

            if (sale.Status != SaleStatus.Aberta)
                throw new InvalidOperationException("Apenas vendas em aberto podem ser finalizadas.");
            if (sale.Items == null || sale.Items.Count == 0)
                throw new InvalidOperationException("A venda deve conter pelo menos um item para ser finalizada.");

            var totalPaid = await _salePaymentRepo.GetTotalPaidBySaleIdAsync(saleId);
            if (totalPaid < sale.TotalAmount)
                throw new InvalidOperationException(
                    $"Pagamento insuficiente. Total a pagar: {Formatacao.Reais(sale.TotalAmount)}. Total pago: {Formatacao.Reais(totalPaid)}.");

            var troco = totalPaid - sale.TotalAmount;
            if (troco > 0)
            {
                // Troco sai da gaveta: só existe se houve dinheiro, e não pode passar do que foi pago em dinheiro.
                var pagoEmDinheiro = sale.Payments?
                    .Where(p => p.PaymentMethod?.Type == PaymentMethodType.Cash)
                    .Sum(p => p.Amount) ?? 0m;

                if (troco > pagoEmDinheiro)
                    throw new BusinessException("change_without_cash",
                            $"O valor pago passa do total em {Formatacao.Reais(troco)}, mas só pagamento em dinheiro gera troco. Ajuste os pagamentos.")
                        .With("excess", troco)
                        .With("cashPaid", pagoEmDinheiro);
            }

            return await _repo.FinalizeSaleAsync(saleId, troco);
        }

        public async Task<int> CancelSaleAsync(Guid saleId)
        {
            if (saleId == Guid.Empty)
                throw new ArgumentException("SaleId inválido.", nameof(saleId));

            return await _repo.CancelSaleAsync(saleId);
        }

        public Task<byte[]?> DownloadSalesReportAsync(DateTime startDate, DateTime endDate)
        {
            throw new NotImplementedException();
        }
    }
}
