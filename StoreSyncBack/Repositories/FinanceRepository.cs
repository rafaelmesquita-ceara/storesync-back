using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class FinanceRepository : IFinanceRepository
    {
        private readonly IDbConnection _db;

        private const string SelectColumns = @"
            finance_id      AS FinanceId,
            reference       AS Reference,
            description     AS Description,
            amount          AS Amount,
            due_date        AS DueDate,
            status          AS Status,
            type            AS Type,
            title_type      AS TitleType,
            settled_amount  AS SettledAmount,
            settled_at      AS SettledAt,
            settled_note    AS SettledNote,
            parent_id       AS ParentId,
            client_id       AS ClientId,
            (SELECT c.name FROM client c WHERE c.client_id = finance.client_id) AS ClientName,
            created_at      AS CreatedAt";

        public FinanceRepository(IDbConnection db)
        {
            _db = db;
        }

        public async Task<PaginatedResult<Finance>> GetAllFinanceAsync(int limit = 50, int offset = 0)
        {
            var countSql = "SELECT COUNT(*) FROM finance;";
            var totalCount = await _db.ExecuteScalarAsync<int>(countSql);

            var sql = $@"
                SELECT {SelectColumns}
                FROM finance
                ORDER BY due_date DESC
                LIMIT @Limit OFFSET @Offset;";
            var result = await _db.QueryAsync<Finance>(sql, new { Limit = limit, Offset = offset });

            return new PaginatedResult<Finance>
            {
                Items = result,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        public async Task<PaginatedResult<Finance>> GetAllByTypeAsync(int type, int limit = 50, int offset = 0)
        {
            var countSql = "SELECT COUNT(*) FROM finance WHERE type = @Type;";
            var totalCount = await _db.ExecuteScalarAsync<int>(countSql, new { Type = type });

            var sql = $@"
                SELECT {SelectColumns}
                FROM finance
                WHERE type = @Type
                ORDER BY due_date DESC
                LIMIT @Limit OFFSET @Offset;";
            var result = await _db.QueryAsync<Finance>(sql, new { Type = type, Limit = limit, Offset = offset });

            return new PaginatedResult<Finance>
            {
                Items = result,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        public async Task<PaginatedResult<Finance>> SearchFinanceAsync(FinanceFilter filter, DateTime today, int limit, int offset)
        {
            var f = MontarFiltro(filter, today);

            // Só em aberto → o que vence primeiro no topo; senão, mais recentes primeiro
            var soAbertos = filter.Prazo != null || (filter.Status is { Count: > 0 } && filter.Status.All(s => s == FinanceStatus.Aberto));
            var ordem = soAbertos ? "due_date ASC, created_at ASC" : "due_date DESC, created_at DESC";

            var totalCount = await _db.ExecuteScalarAsync<int>($"SELECT COUNT(*) FROM finance {f.Where};", f.Params);

            f.Params.Add("Limit", limit);
            f.Params.Add("Offset", offset);
            var result = await _db.QueryAsync<Finance>($@"
                SELECT {SelectColumns}
                FROM finance
                {f.Where}
                ORDER BY {ordem}
                LIMIT @Limit OFFSET @Offset;", f.Params);

            return new PaginatedResult<Finance>
            {
                Items = result,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        private static SqlFiltro MontarFiltro(FinanceFilter filter, DateTime today)
        {
            var hoje = today.Date;
            var f = new SqlFiltro()
                .Busca(filter.Search, new[] { "reference", "description" })
                .Periodo("due_date", filter.From, filter.To);
            if (filter.Type.HasValue) f.E("type = @Type", "Type", filter.Type.Value);
            if (filter.ClientId.HasValue) f.E("client_id = @ClientId", "ClientId", filter.ClientId.Value);
            if (filter.Status is { Count: > 0 }) f.E("status = ANY(@Status)", "Status", filter.Status.Distinct().ToArray());

            // Atalhos dos cards: só títulos em aberto
            switch (filter.Prazo)
            {
                case FinancePrazo.Vencidos:
                    f.E($"status = {FinanceStatus.Aberto}").E("due_date < @Hoje", "Hoje", hoje);
                    break;
                case FinancePrazo.Hoje:
                    f.E($"status = {FinanceStatus.Aberto}").E("due_date >= @Hoje", "Hoje", hoje).E("due_date < @Amanha", "Amanha", hoje.AddDays(1));
                    break;
                case FinancePrazo.Proximos7Dias:
                    f.E($"status = {FinanceStatus.Aberto}").E("due_date >= @Amanha", "Amanha", hoje.AddDays(1)).E("due_date < @Limite", "Limite", hoje.AddDays(8));
                    break;
            }
            return f;
        }

        private sealed class FinanceSummaryRow
        {
            public int VencidosCount { get; set; }
            public decimal VencidosTotal { get; set; }
            public int HojeCount { get; set; }
            public decimal HojeTotal { get; set; }
            public int ProximosCount { get; set; }
            public decimal ProximosTotal { get; set; }
            public int AbertoCount { get; set; }
            public decimal AbertoTotal { get; set; }
        }

        public async Task<FinanceSummary> GetFinanceSummaryAsync(int? type, DateTime today)
        {
            var hoje = today.Date;
            var f = new SqlFiltro().E($"status = {FinanceStatus.Aberto}");
            if (type.HasValue) f.E("type = @Type", "Type", type.Value);
            f.Params.Add("Hoje", hoje);
            f.Params.Add("Amanha", hoje.AddDays(1));
            f.Params.Add("Limite", hoje.AddDays(8));

            var row = await _db.QuerySingleAsync<FinanceSummaryRow>($@"
                SELECT
                    COUNT(*) FILTER (WHERE due_date < @Hoje)::int AS VencidosCount,
                    COALESCE(SUM(amount) FILTER (WHERE due_date < @Hoje), 0) AS VencidosTotal,
                    COUNT(*) FILTER (WHERE due_date >= @Hoje AND due_date < @Amanha)::int AS HojeCount,
                    COALESCE(SUM(amount) FILTER (WHERE due_date >= @Hoje AND due_date < @Amanha), 0) AS HojeTotal,
                    COUNT(*) FILTER (WHERE due_date >= @Amanha AND due_date < @Limite)::int AS ProximosCount,
                    COALESCE(SUM(amount) FILTER (WHERE due_date >= @Amanha AND due_date < @Limite), 0) AS ProximosTotal,
                    COUNT(*)::int AS AbertoCount,
                    COALESCE(SUM(amount), 0) AS AbertoTotal
                FROM finance
                {f.Where};", f.Params);

            return new FinanceSummary
            {
                Vencidos = new FinanceSummaryBucket { Count = row.VencidosCount, Total = row.VencidosTotal },
                Hoje = new FinanceSummaryBucket { Count = row.HojeCount, Total = row.HojeTotal },
                Proximos7Dias = new FinanceSummaryBucket { Count = row.ProximosCount, Total = row.ProximosTotal },
                EmAberto = new FinanceSummaryBucket { Count = row.AbertoCount, Total = row.AbertoTotal },
            };
        }

        public async Task<Finance?> GetFinanceByIdAsync(Guid financeId)
        {
            var sql = $@"
                SELECT {SelectColumns}
                FROM finance
                WHERE finance_id = @Id;";
            return await _db.QueryFirstOrDefaultAsync<Finance?>(sql, new { Id = financeId });
        }

        public async Task<Finance?> GetResidualByParentIdAsync(Guid parentId)
        {
            var sql = $@"
                SELECT {SelectColumns}
                FROM finance
                WHERE parent_id = @ParentId
                  AND title_type = {FinanceTitleType.Residual}
                LIMIT 1;";
            return await _db.QueryFirstOrDefaultAsync<Finance?>(sql, new { ParentId = parentId });
        }

        /// <summary>
        /// Cadeia do título: sobe pelo parent_id até o original e desce por todos os residuais.
        /// </summary>
        public async Task<IEnumerable<Finance>> GetChainAsync(Guid financeId)
        {
            var sql = $@"
                WITH RECURSIVE acima AS (
                    SELECT finance_id, parent_id FROM finance WHERE finance_id = @Id
                    UNION ALL
                    SELECT p.finance_id, p.parent_id
                    FROM finance p JOIN acima a ON p.finance_id = a.parent_id
                ),
                raiz AS (
                    SELECT finance_id FROM acima WHERE parent_id IS NULL LIMIT 1
                ),
                abaixo AS (
                    SELECT finance_id FROM raiz
                    UNION ALL
                    SELECT c.finance_id
                    FROM finance c JOIN abaixo b ON c.parent_id = b.finance_id
                )
                SELECT {SelectColumns}
                FROM finance
                WHERE finance_id IN (SELECT finance_id FROM abaixo)
                ORDER BY created_at ASC;";
            return await _db.QueryAsync<Finance>(sql, new { Id = financeId });
        }

        public async Task<FinanceSummaryBucket> GetFilteredTotalsAsync(FinanceFilter filter, DateTime today)
        {
            var f = MontarFiltro(filter, today);
            return await _db.QuerySingleAsync<FinanceSummaryBucket>($@"
                SELECT COUNT(*)::int AS Count, COALESCE(SUM(amount), 0) AS Total
                FROM finance
                {f.Where};", f.Params);
        }

        public async Task<int> CreateFinanceAsync(Finance finance)
        {
            if (finance.FinanceId == Guid.Empty)
                finance.FinanceId = Guid.NewGuid();

            if (finance.CreatedAt == default)
                finance.CreatedAt = BrazilDateTime.Now;

            var sql = @"
                INSERT INTO finance (
                    finance_id, reference, description, amount, due_date,
                    status, type, title_type, settled_amount, settled_at,
                    settled_note, parent_id, client_id, created_at
                ) VALUES (
                    @FinanceId, @Reference, @Description, @Amount, @DueDate,
                    @Status, @Type, @TitleType, @SettledAmount, @SettledAt,
                    @SettledNote, @ParentId, @ClientId, @CreatedAt
                );";
            return await _db.ExecuteAsync(sql, new
            {
                finance.FinanceId, finance.Reference, finance.Description, finance.Amount, finance.DueDate,
                finance.Status, finance.Type, finance.TitleType, finance.SettledAmount, finance.SettledAt,
                finance.SettledNote, finance.ParentId, finance.ClientId, finance.CreatedAt
            });
        }

        public async Task<int> UpdateFinanceAsync(Finance finance)
        {
            var sql = @"
                UPDATE finance
                SET
                    reference    = @Reference,
                    description  = @Description,
                    amount       = @Amount,
                    due_date     = @DueDate,
                    type         = @Type,
                    client_id    = @ClientId
                WHERE finance_id = @FinanceId;";
            return await _db.ExecuteAsync(sql, new
            {
                finance.Reference,
                finance.Description,
                finance.Amount,
                finance.DueDate,
                finance.Type,
                finance.ClientId,
                finance.FinanceId
            });
        }

        public async Task<int> DeleteFinanceAsync(Guid financeId)
        {
            var sql = "DELETE FROM finance WHERE finance_id = @Id;";
            return await _db.ExecuteAsync(sql, new { Id = financeId });
        }

        public async Task<int> SettleAsync(Guid financeId, decimal settledAmount, DateTime settledAt, string? settledNote, int status)
        {
            var sql = @"
                UPDATE finance
                SET
                    status         = @Status,
                    settled_amount = @SettledAmount,
                    settled_at     = @SettledAt,
                    settled_note   = @SettledNote
                WHERE finance_id = @FinanceId;";
            return await _db.ExecuteAsync(sql, new
            {
                Status = status,
                SettledAmount = settledAmount,
                SettledAt = settledAt,
                SettledNote = settledNote,
                FinanceId = financeId
            });
        }

        public async Task<int> CancelSettlementAsync(Guid financeId)
        {
            var sql = @"
                UPDATE finance
                SET
                    status         = @Status,
                    settled_amount = NULL,
                    settled_at     = NULL,
                    settled_note   = NULL
                WHERE finance_id = @FinanceId;";
            return await _db.ExecuteAsync(sql, new
            {
                Status = FinanceStatus.Aberto,
                FinanceId = financeId
            });
        }
    }
}
