using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Services
{
    public class ClientService : IClientService, IClientQueryService, IClientSummaryService
    {
        private readonly IClientRepository _repo;

        public ClientService(IClientRepository repo)
        {
            _repo = repo;
        }

        public Task<PaginatedResult<Client>> GetAllClientsAsync(int limit = 50, int offset = 0)
        {
            return _repo.GetAllClientsAsync(limit, offset);
        }

        public Task<PaginatedResult<Client>> SearchClientsAsync(ClientFilter filter, int limit = 50, int offset = 0)
        {
            filter.Search = FiltroValidacao.Busca(filter.Search);
            FiltroValidacao.Status(filter.Status, "status", ClientStatus.Ativo, ClientStatus.Inativo, ClientStatus.Bloqueado);
            filter.Sort = FiltroValidacao.Opcao(filter.Sort, ClientFilter.Sorts, "sort");
            return _repo.SearchClientsAsync(filter, limit, offset);
        }

        public Task<Client?> GetClientByIdAsync(Guid clientId)
        {
            return _repo.GetClientByIdAsync(clientId);
        }

        public async Task<int> CreateClientAsync(Client client)
        {
            if (client == null)
                throw new ArgumentNullException(nameof(client));

            if (string.IsNullOrWhiteSpace(client.Name))
                throw new ArgumentException("Nome é obrigatório.", nameof(client.Name));

            await GarantirUnicosAsync(client, null);

            if (client.ClientId == Guid.Empty)
                client.ClientId = Guid.NewGuid();

            if (client.CreatedAt == default)
                client.CreatedAt = BrazilDateTime.Now;

            return await _repo.CreateClientAsync(client);
        }

        public async Task<int> UpdateClientAsync(Client client)
        {
            if (client == null)
                throw new ArgumentNullException(nameof(client));

            if (client.ClientId == Guid.Empty)
                throw new ArgumentException("ClientId inválido.", nameof(client.ClientId));

            if (string.IsNullOrWhiteSpace(client.Name))
                throw new ArgumentException("Nome é obrigatório.", nameof(client.Name));

            await GarantirUnicosAsync(client, client.ClientId);

            return await _repo.UpdateClientAsync(client);
        }

        public async Task<ClientSummary> GetClientSummaryAsync(Guid clientId)
        {
            _ = await _repo.GetClientByIdAsync(clientId)
                ?? throw new KeyNotFoundException("Cliente não encontrado.");

            var resumo = await _repo.GetPurchaseSummaryAsync(clientId);
            resumo.TicketMedio = resumo.Compras == 0 ? 0m : Math.Round(resumo.TotalComprado / resumo.Compras, 2);
            resumo.AReceber = null; // K6: financeiro ainda não tem vínculo com cliente
            return resumo;
        }

        /// <summary>CPF/CNPJ (só dígitos) e e-mail (sem diferenciar maiúsculas) não podem repetir.</summary>
        private async Task GarantirUnicosAsync(Client client, Guid? clientId)
        {
            client.CpfCnpj = Duplicidade.Texto(client.CpfCnpj);
            client.Email = Duplicidade.Texto(client.Email);

            var documento = Duplicidade.Digitos(client.CpfCnpj);
            if (documento != null)
            {
                var existente = await _repo.FindDuplicateDocumentAsync(documento, clientId);
                if (existente is { Exists: true })
                {
                    var tipo = documento.Length == 14 ? "CNPJ" : documento.Length == 11 ? "CPF" : "documento";
                    Duplicidade.Garantir(existente, "cpfCnpj", $"Este {tipo} já é de {Duplicidade.Descrever(existente)}.");
                }
            }

            var email = Duplicidade.Minusculo(client.Email);
            if (email != null)
            {
                var existente = await _repo.FindDuplicateEmailAsync(email, clientId);
                if (existente is { Exists: true })
                    Duplicidade.Garantir(existente, "email", $"Este e-mail já é de {Duplicidade.Descrever(existente)}.");
            }
        }

        public Task<int> DeleteClientAsync(Guid clientId)
        {
            if (clientId == Guid.Empty)
                throw new ArgumentException("ClientId inválido.", nameof(clientId));

            return _repo.DeleteClientAsync(clientId);
        }
    }
}
