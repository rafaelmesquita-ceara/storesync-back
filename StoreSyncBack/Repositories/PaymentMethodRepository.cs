using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class PaymentMethodRepository : IPaymentMethodRepository
    {
        private readonly IDbConnection _db;

        public PaymentMethodRepository(IDbConnection db)
        {
            _db = db;
        }

        public async Task<IEnumerable<PaymentMethod>> GetAllAsync(bool includeInactive = false)
        {
            var sqlMethods = @"
                SELECT
                    payment_method_id AS PaymentMethodId,
                    name              AS Name,
                    type              AS Type,
                    status            AS Status,
                    sort_order        AS SortOrder,
                    created_at        AS CreatedAt,
                    updated_at        AS UpdatedAt
                FROM payment_method
                WHERE (@IncludeInactive OR status = 1)
                ORDER BY sort_order, name;
            ";

            var methods = (await _db.QueryAsync<PaymentMethod>(sqlMethods, new { IncludeInactive = includeInactive })).ToList();

            if (methods.Count == 0)
                return methods;

            var methodIds = methods.Select(m => m.PaymentMethodId).ToList();

            var sqlRates = @"
                SELECT
                    rate_id           AS RateId,
                    payment_method_id AS PaymentMethodId,
                    installments      AS Installments,
                    rate_percentage   AS RatePercentage,
                    created_at        AS CreatedAt
                FROM payment_method_rate
                WHERE payment_method_id = ANY(@Ids)
                ORDER BY installments;
            ";

            var rates = (await _db.QueryAsync<PaymentMethodRate>(sqlRates, new { Ids = methodIds })).ToList();

            foreach (var m in methods)
                m.Rates = rates.Where(r => r.PaymentMethodId == m.PaymentMethodId).ToList();

            return methods;
        }

        public async Task<PaymentMethod?> GetByIdAsync(Guid id)
        {
            var sql = @"
                SELECT
                    payment_method_id AS PaymentMethodId,
                    name              AS Name,
                    type              AS Type,
                    status            AS Status,
                    sort_order        AS SortOrder,
                    created_at        AS CreatedAt,
                    updated_at        AS UpdatedAt
                FROM payment_method
                WHERE payment_method_id = @Id;
            ";

            var pm = await _db.QueryFirstOrDefaultAsync<PaymentMethod>(sql, new { Id = id });
            if (pm == null)
                return null;

            pm.Rates = (await GetRatesByMethodIdAsync(id)).ToList();
            return pm;
        }

        public async Task<Guid> CreateAsync(PaymentMethod pm)
        {
            if (pm.PaymentMethodId == Guid.Empty)
                pm.PaymentMethodId = Guid.NewGuid();

            pm.CreatedAt = BrazilDateTime.Now;
            pm.UpdatedAt = BrazilDateTime.Now;

            var sql = @"
                INSERT INTO payment_method (payment_method_id, name, type, status, sort_order, created_at, updated_at)
                VALUES (@PaymentMethodId, @Name, @Type, @Status,
                        (SELECT COALESCE(MAX(sort_order), 0) + 1 FROM payment_method),
                        @CreatedAt, @UpdatedAt);
            ";

            await _db.ExecuteAsync(sql, pm);
            return pm.PaymentMethodId;
        }

        public async Task<int> UpdateAsync(PaymentMethod pm)
        {
            pm.UpdatedAt = BrazilDateTime.Now;

            var sql = @"
                UPDATE payment_method
                SET name       = @Name,
                    type       = @Type,
                    status     = @Status,
                    updated_at = @UpdatedAt
                WHERE payment_method_id = @PaymentMethodId;
            ";

            return await _db.ExecuteAsync(sql, pm);
        }

        public async Task<int> DeleteAsync(Guid id)
        {
            var sql = @"
                DELETE FROM payment_method WHERE payment_method_id = @Id;
            ";

            // Exclusão física: o service só chama quando a forma nunca foi usada em venda (taxas saem em cascata).
            return await _db.ExecuteAsync(sql, new { Id = id });
        }

        public async Task<bool> IsUsedInSalesAsync(Guid id)
        {
            var sql = "SELECT COUNT(1) FROM sale_payment WHERE payment_method_id = @Id;";
            var count = await _db.ExecuteScalarAsync<int>(sql, new { Id = id });
            return count > 0;
        }

        public async Task<IEnumerable<PaymentMethodRate>> GetRatesByMethodIdAsync(Guid methodId)
        {
            var sql = @"
                SELECT
                    rate_id           AS RateId,
                    payment_method_id AS PaymentMethodId,
                    installments      AS Installments,
                    rate_percentage   AS RatePercentage,
                    created_at        AS CreatedAt
                FROM payment_method_rate
                WHERE payment_method_id = @Id
                ORDER BY installments;
            ";

            return await _db.QueryAsync<PaymentMethodRate>(sql, new { Id = methodId });
        }

        public async Task<Guid> AddRateAsync(PaymentMethodRate rate)
        {
            if (rate.RateId == Guid.Empty)
                rate.RateId = Guid.NewGuid();

            rate.CreatedAt = BrazilDateTime.Now;

            var sql = @"
                INSERT INTO payment_method_rate (rate_id, payment_method_id, installments, rate_percentage, created_at)
                VALUES (@RateId, @PaymentMethodId, @Installments, @RatePercentage, @CreatedAt);
            ";

            await _db.ExecuteAsync(sql, rate);
            return rate.RateId;
        }

        public async Task<int> DeleteRateAsync(Guid rateId)
        {
            return await _db.ExecuteAsync(
                "DELETE FROM payment_method_rate WHERE rate_id = @Id;",
                new { Id = rateId });
        }

        public async Task UpdateSortOrderAsync(IReadOnlyList<Guid> orderedIds)
        {
            // Uma instrução só: posição = índice na lista (1, 2, 3...).
            var sql = @"
                UPDATE payment_method pm
                SET sort_order = ordem.pos,
                    updated_at = @UpdatedAt
                FROM UNNEST(@Ids) WITH ORDINALITY AS ordem(id, pos)
                WHERE pm.payment_method_id = ordem.id;
            ";

            await _db.ExecuteAsync(sql, new { Ids = orderedIds.ToArray(), UpdatedAt = BrazilDateTime.Now });
        }
    }
}
