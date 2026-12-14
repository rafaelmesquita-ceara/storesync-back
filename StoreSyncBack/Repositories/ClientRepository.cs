using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class ClientRepository : IClientRepository
    {
        private readonly IDbConnection _db;

        public ClientRepository(IDbConnection db)
        {
            _db = db;
        }

        public Task<PaginatedResult<Client>> GetAllClientsAsync(int limit = 50, int offset = 0)
            => SearchClientsAsync(new ClientFilter(), limit, offset);

        private static readonly Dictionary<string, string> ClientSorts = new()
        {
            ["name"] = "name ASC",
            ["-name"] = "name DESC",
            ["recent"] = "created_at DESC, name ASC",
        };

        public async Task<PaginatedResult<Client>> SearchClientsAsync(ClientFilter filter, int limit, int offset)
        {
            var f = new SqlFiltro().Busca(filter.Search,
                new[] { "name", "reference", "email" },
                new[] { "cpf_cnpj", "phone" });
            if (filter.Status.HasValue) f.E("status = @Status", "Status", filter.Status.Value);
            // PDV: inativo some da busca; bloqueado aparece (com aviso) e a venda é recusada
            if (filter.ParaVenda == true) f.E($"status <> {ClientStatus.Inativo}");

            var totalCount = await _db.ExecuteScalarAsync<int>($"SELECT COUNT(*) FROM client {f.Where};", f.Params);

            f.Params.Add("Limit", limit);
            f.Params.Add("Offset", offset);
            var sql = $@"
                SELECT
                    client_id           AS ClientId,
                    reference           AS Reference,
                    name                AS Name,
                    cpf_cnpj            AS CpfCnpj,
                    phone               AS Phone,
                    email               AS Email,
                    address             AS Address,
                    address_number      AS AddressNumber,
                    address_complement  AS AddressComplement,
                    city                AS City,
                    state               AS State,
                    postal_code         AS PostalCode,
                    status              AS Status,
                    created_at          AS CreatedAt,
                    updated_at          AS UpdatedAt
                FROM client
                {f.Where}
                ORDER BY {SqlFiltro.OrderBy(filter.Sort, ClientSorts, ClientSorts["name"])}
                LIMIT @Limit OFFSET @Offset;
            ";
            var result = await _db.QueryAsync<Client>(sql, f.Params);

            return new PaginatedResult<Client>
            {
                Items = result,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        public async Task<Client?> GetClientByIdAsync(Guid clientId)
        {
            var sql = @"
                SELECT
                    client_id           AS ClientId,
                    reference           AS Reference,
                    name                AS Name,
                    cpf_cnpj            AS CpfCnpj,
                    phone               AS Phone,
                    email               AS Email,
                    address             AS Address,
                    address_number      AS AddressNumber,
                    address_complement  AS AddressComplement,
                    city                AS City,
                    state               AS State,
                    postal_code         AS PostalCode,
                    status              AS Status,
                    created_at          AS CreatedAt,
                    updated_at          AS UpdatedAt
                FROM client
                WHERE client_id = @Id;
            ";
            return await _db.QueryFirstOrDefaultAsync<Client?>(sql, new { Id = clientId });
        }

        public async Task<int> CreateClientAsync(Client client)
        {
            if (client.ClientId == Guid.Empty)
                client.ClientId = Guid.NewGuid();

            if (client.CreatedAt == default)
                client.CreatedAt = BrazilDateTime.Now;

            client.UpdatedAt = client.CreatedAt;

            var sql = @"
                INSERT INTO client (
                    client_id, name, cpf_cnpj, phone, email,
                    address, address_number, address_complement,
                    city, state, postal_code, status, created_at, updated_at
                )
                VALUES (
                    @ClientId, @Name, @CpfCnpj, @Phone, @Email,
                    @Address, @AddressNumber, @AddressComplement,
                    @City, @State, @PostalCode, @Status, @CreatedAt, @UpdatedAt
                )
                RETURNING reference;
            ";
            client.Reference = await _db.ExecuteScalarAsync<string>(sql, client);
            return 1;
        }

        public async Task<int> UpdateClientAsync(Client client)
        {
            client.UpdatedAt = BrazilDateTime.Now;

            var sql = @"
                UPDATE client
                SET
                    name               = @Name,
                    cpf_cnpj           = @CpfCnpj,
                    phone              = @Phone,
                    email              = @Email,
                    address            = @Address,
                    address_number     = @AddressNumber,
                    address_complement = @AddressComplement,
                    city               = @City,
                    state              = @State,
                    postal_code        = @PostalCode,
                    status             = @Status,
                    updated_at         = @UpdatedAt
                WHERE client_id = @ClientId;
            ";
            return await _db.ExecuteAsync(sql, new
            {
                client.Name,
                client.CpfCnpj,
                client.Phone,
                client.Email,
                client.Address,
                client.AddressNumber,
                client.AddressComplement,
                client.City,
                client.State,
                client.PostalCode,
                client.Status,
                client.UpdatedAt,
                client.ClientId
            });
        }

        public async Task<int> DeleteClientAsync(Guid clientId)
        {
            var sql = "DELETE FROM client WHERE client_id = @Id;";
            return await _db.ExecuteAsync(sql, new { Id = clientId });
        }

        public async Task<DuplicateCheck> FindDuplicateDocumentAsync(string digits, Guid? excludeId)
        {
            return await _db.QueryFirstOrDefaultAsync<DuplicateCheck>(@"
                SELECT TRUE AS ""Exists"", client_id AS Id, name AS Name, reference AS Reference
                FROM client
                WHERE regexp_replace(COALESCE(cpf_cnpj, ''), '\D', '', 'g') = @Valor
                  AND (@ExcludeId::uuid IS NULL OR client_id <> @ExcludeId::uuid)
                LIMIT 1;", new { Valor = digits, ExcludeId = excludeId }) ?? DuplicateCheck.None;
        }

        public async Task<DuplicateCheck> FindDuplicateEmailAsync(string email, Guid? excludeId)
        {
            return await _db.QueryFirstOrDefaultAsync<DuplicateCheck>(@"
                SELECT TRUE AS ""Exists"", client_id AS Id, name AS Name, reference AS Reference
                FROM client
                WHERE lower(trim(email)) = lower(trim(@Valor))
                  AND (@ExcludeId::uuid IS NULL OR client_id <> @ExcludeId::uuid)
                LIMIT 1;", new { Valor = email, ExcludeId = excludeId }) ?? DuplicateCheck.None;
        }

        public Task<ClientSummary> GetPurchaseSummaryAsync(Guid clientId) =>
            _db.QuerySingleAsync<ClientSummary>($@"
                SELECT COALESCE(SUM(total_amount), 0) AS TotalComprado,
                       COUNT(*)::int AS Compras,
                       MAX(sale_date) AS UltimaCompra,
                       (SELECT COALESCE(SUM(amount), 0) FROM finance
                         WHERE client_id = @Id AND type = {FinanceType.Receber}
                           AND status = {FinanceStatus.Aberto}) AS AReceber
                FROM sale
                WHERE client_id = @Id AND status = {SaleStatus.Finalizada};", new { Id = clientId });
    }
}
