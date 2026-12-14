using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    public class FinanceService : IFinanceService, IFinanceQueryService, IFinanceSettlementService
    {
        private readonly IFinanceRepository _repo;
        private readonly IClientRepository? _clients;

        public FinanceService(IFinanceRepository repo, IClientRepository? clients = null)
        {
            _repo = repo;
            _clients = clients;
        }

        public Task<PaginatedResult<Finance>> GetAllFinanceAsync(int limit = 50, int offset = 0)
            => _repo.GetAllFinanceAsync(limit, offset);

        public Task<PaginatedResult<Finance>> GetAllByTypeAsync(int type, int limit = 50, int offset = 0)
            => _repo.GetAllByTypeAsync(type, limit, offset);

        public Task<Finance?> GetFinanceByIdAsync(Guid financeId)
            => _repo.GetFinanceByIdAsync(financeId);

        public async Task<int> CreateFinanceAsync(Finance finance)
        {
            if (finance == null)
                throw new ArgumentNullException(nameof(finance));

            if (string.IsNullOrWhiteSpace(finance.Description))
                throw new ArgumentException("Descrição é obrigatória.", nameof(finance.Description));

            if (finance.Amount <= 0)
                throw new ArgumentException("Valor deve ser maior que zero.", nameof(finance.Amount));

            if (finance.DueDate == default)
                throw new ArgumentException("Data de vencimento é obrigatória.", nameof(finance.DueDate));

            if (finance.Status == 0)
                finance.Status = FinanceStatus.Aberto;

            if (finance.Type == 0)
                finance.Type = FinanceType.Pagar;

            if (finance.TitleType == 0)
                finance.TitleType = FinanceTitleType.Original;

            if (finance.CreatedAt == default)
                finance.CreatedAt = BrazilDateTime.Now;

            await ValidarClienteAsync(finance);

            return await _repo.CreateFinanceAsync(finance);
        }

        public Task<PaginatedResult<Finance>> SearchFinanceAsync(FinanceFilter filter, int limit = 50, int offset = 0)
        {
            NormalizarFiltro(filter);
            return _repo.SearchFinanceAsync(filter, BrazilDateTime.Now.Date, limit, offset);
        }

        /// <summary>Também usado pela exportação: mesmo filtro, mesmas regras.</summary>
        internal static void NormalizarFiltro(FinanceFilter filter)
        {
            filter.Search = FiltroValidacao.Busca(filter.Search);
            FiltroValidacao.Periodo(filter.From, filter.To);
            ValidarTipo(filter.Type);
            foreach (var status in filter.Status ?? new List<int>())
                FiltroValidacao.Status(status, "status", FinanceStatus.Aberto, FinanceStatus.Liquidado, FinanceStatus.LiquidadoParcialmente);
            filter.Prazo = FiltroValidacao.Opcao(filter.Prazo, FinancePrazo.Todos, "prazo");
        }

        public Task<FinanceSummary> GetFinanceSummaryAsync(int? type)
        {
            ValidarTipo(type);
            return _repo.GetFinanceSummaryAsync(type, BrazilDateTime.Now.Date);
        }

        private static void ValidarTipo(int? type) =>
            FiltroValidacao.Status(type, "type", FinanceType.Pagar, FinanceType.Receber);

        /// <summary>Só títulos em aberto podem ser editados (liquidado tem histórico e talvez residual).</summary>
        public async Task<int> UpdateFinanceAsync(Finance finance)
        {
            if (finance == null)
                throw new ArgumentNullException(nameof(finance));

            if (finance.FinanceId == Guid.Empty)
                throw new ArgumentException("FinanceId inválido.", nameof(finance.FinanceId));

            if (finance.Amount <= 0)
                throw new ArgumentException("Valor deve ser maior que zero.", nameof(finance.Amount));

            var atual = await _repo.GetFinanceByIdAsync(finance.FinanceId);
            if (atual == null)
                return 0;

            if (atual.Status != FinanceStatus.Aberto)
                throw NaoAberto(atual, "editados");

            if (finance.Type == 0)
                finance.Type = atual.Type;
            await ValidarClienteAsync(finance);

            return await _repo.UpdateFinanceAsync(finance);
        }

        public async Task<int> DeleteFinanceAsync(Guid financeId)
        {
            if (financeId == Guid.Empty)
                throw new ArgumentException("FinanceId inválido.", nameof(financeId));

            var finance = await _repo.GetFinanceByIdAsync(financeId);
            if (finance == null)
                throw new KeyNotFoundException("Registro financeiro não encontrado.");

            if (finance.Status != FinanceStatus.Aberto)
                throw NaoAberto(finance, "excluídos");

            return await _repo.DeleteFinanceAsync(financeId);
        }

        public async Task SettleAsync(Guid financeId, decimal settledAmount, string? note)
        {
            var (finance, preview) = await PrepararLiquidacaoAsync(financeId, settledAmount);
            var settledAt = BrazilDateTime.Now;

            await _repo.SettleAsync(financeId, settledAmount, settledAt, note, preview.Status);

            if (preview.Status == FinanceStatus.LiquidadoParcialmente)
            {
                var residual = new Finance
                {
                    Amount      = preview.ValorResidual,
                    Description = finance.Description,
                    Reference   = preview.ReferenciaResidual,
                    DueDate     = finance.DueDate,
                    Type        = finance.Type,
                    TitleType   = FinanceTitleType.Residual,
                    Status      = FinanceStatus.Aberto,
                    ParentId    = financeId,
                    ClientId    = finance.ClientId,
                    CreatedAt   = BrazilDateTime.Now
                };

                await _repo.CreateFinanceAsync(residual);
            }
        }

        public async Task<SettlePreview> PreviewSettleAsync(Guid financeId, decimal settledAmount)
        {
            var (_, preview) = await PrepararLiquidacaoAsync(financeId, settledAmount);
            return preview;
        }

        public async Task<IEnumerable<Finance>> GetChainAsync(Guid financeId)
        {
            _ = await _repo.GetFinanceByIdAsync(financeId)
                ?? throw new KeyNotFoundException("Registro financeiro não encontrado.");
            return await _repo.GetChainAsync(financeId);
        }

        public async Task CancelSettlementAsync(Guid financeId)
        {
            if (financeId == Guid.Empty)
                throw new ArgumentException("FinanceId inválido.", nameof(financeId));

            var finance = await _repo.GetFinanceByIdAsync(financeId);
            if (finance == null)
                throw new KeyNotFoundException("Registro financeiro não encontrado.");

            if (finance.Status == FinanceStatus.Aberto)
                throw new BusinessException("finance_not_settled", "Este título já está em aberto.");

            if (finance.Status == FinanceStatus.LiquidadoParcialmente)
            {
                var residual = await _repo.GetResidualByParentIdAsync(financeId);
                if (residual != null)
                    throw new BusinessException("finance_has_residual",
                            $"Não é possível cancelar a liquidação: existe o residual {residual.Reference} vinculado. " +
                            "Exclua o residual primeiro e tente novamente.")
                        .With("residualId", residual.FinanceId)
                        .With("residualReference", residual.Reference);
            }

            await _repo.CancelSettlementAsync(financeId);
        }

        /// <summary>Validações da liquidação e o resultado previsto (usado pela prévia e pelo liquidar).</summary>
        private async Task<(Finance Finance, SettlePreview Preview)> PrepararLiquidacaoAsync(Guid financeId, decimal settledAmount)
        {
            if (financeId == Guid.Empty)
                throw new ArgumentException("FinanceId inválido.", nameof(financeId));

            var finance = await _repo.GetFinanceByIdAsync(financeId)
                ?? throw new KeyNotFoundException("Registro financeiro não encontrado.");

            if (finance.Status != FinanceStatus.Aberto)
                throw NaoAberto(finance, "liquidados");

            if (settledAmount <= 0)
                throw new ArgumentException("O valor liquidado deve ser maior que zero.", nameof(settledAmount));

            if (settledAmount > finance.Amount)
                throw new ArgumentException(
                    $"O valor liquidado não pode ser maior que o valor da conta ({Formatacao.Reais(finance.Amount)}).", nameof(settledAmount));

            var total = settledAmount == finance.Amount;
            var residual = finance.Amount - settledAmount;

            return (finance, new SettlePreview
            {
                Status = total ? FinanceStatus.Liquidado : FinanceStatus.LiquidadoParcialmente,
                ValorLiquidado = settledAmount,
                ValorResidual = total ? 0m : residual,
                ReferenciaResidual = total ? null : await ReferenciaResidualAsync(finance),
                Descricao = total
                    ? $"Liquidar {Formatacao.Reais(settledAmount)}"
                    : $"Liquidar {Formatacao.Reais(settledAmount)} e gerar residual de {Formatacao.Reais(residual)}"
            });
        }

        private const int ReferenciaMax = 100;

        /// <summary>
        /// Residual recebe "{ref do original}-R{n}": NF 8790 → NF 8790-R1 → NF 8790-R2.
        /// n = residuais já existentes na cadeia + 1. Corta a base para caber em VARCHAR(100).
        /// </summary>
        private async Task<string> ReferenciaResidualAsync(Finance finance)
        {
            var baseRef = finance.Reference ?? string.Empty;
            var n = 1;
            if (finance.TitleType == FinanceTitleType.Residual)
            {
                var cadeia = (await _repo.GetChainAsync(finance.FinanceId)).ToList();
                var original = cadeia.FirstOrDefault(f => f.TitleType != FinanceTitleType.Residual);
                if (original != null)
                    baseRef = original.Reference ?? string.Empty;
                n = cadeia.Count(f => f.TitleType == FinanceTitleType.Residual) + 1;
            }

            var sufixo = $"-R{n}";
            baseRef = baseRef.Trim();
            if (baseRef.Length + sufixo.Length > ReferenciaMax)
                baseRef = baseRef[..(ReferenciaMax - sufixo.Length)].TrimEnd();
            return baseRef + sufixo;
        }

        /// <summary>Cliente só em conta a receber, e precisa existir. Guid.Empty = sem cliente.</summary>
        private async Task ValidarClienteAsync(Finance finance)
        {
            if (finance.ClientId == Guid.Empty)
                finance.ClientId = null;
            if (finance.ClientId == null)
                return;

            if (finance.Type != FinanceType.Receber)
                throw new ArgumentException("Só contas a receber têm cliente.", "clientId");

            if (_clients != null && await _clients.GetClientByIdAsync(finance.ClientId.Value) == null)
                throw new ArgumentException("Cliente não encontrado.", "clientId");
        }

        private static BusinessException NaoAberto(Finance finance, string acao) =>
            new BusinessException("finance_not_open", $"Só títulos em aberto podem ser {acao}.")
                .With("status", finance.Status);
    }
}
