namespace SharedModels.Interfaces;

public interface IClientRepository
{
    Task<DuplicateCheck> FindDuplicateDocumentAsync(string digits, Guid? excludeId);
    Task<DuplicateCheck> FindDuplicateEmailAsync(string email, Guid? excludeId);
    Task<ClientSummary> GetPurchaseSummaryAsync(Guid clientId);
    Task<PaginatedResult<Client>> SearchClientsAsync(ClientFilter filter, int limit, int offset);
    Task<PaginatedResult<Client>> GetAllClientsAsync(int limit = 50, int offset = 0);
    Task<Client?> GetClientByIdAsync(Guid clientId);
    Task<int> CreateClientAsync(Client client);
    Task<int> UpdateClientAsync(Client client);
    Task<int> DeleteClientAsync(Guid clientId);
}

public interface IClientService
{
    Task<PaginatedResult<Client>> GetAllClientsAsync(int limit = 50, int offset = 0);
    Task<Client?> GetClientByIdAsync(Guid clientId);
    Task<int> CreateClientAsync(Client client);
    Task<int> UpdateClientAsync(Client client);
    Task<int> DeleteClientAsync(Guid clientId);
}
