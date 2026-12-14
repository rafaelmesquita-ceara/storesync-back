using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class CommissionRepository : ICommissionRepository
    {
        private readonly IDbConnection _db;

        private const string SelectColumns = @"
            c.commission_id AS CommissionId,
            c.employee_id AS EmployeeId,
            c.start_date AS StartDate,
            c.end_date AS EndDate,
            c.reference AS Reference,
            c.observation AS Observation,
            c.commission_rate AS CommissionRate,
            c.total_sales AS TotalSales,
            c.commission_value AS CommissionValue,
            c.created_at AS CreatedAt,
            e.name AS Name,
            e.employee_id AS EmployeeId,
            e.cpf AS Cpf,
            e.role AS Role,
            e.commission_rate AS CommissionRate,
            e.created_at AS CreatedAt";

        public CommissionRepository(IDbConnection db)
        {
            _db = db;
        }

        public Task<PaginatedResult<Commission>> GetAllCommissionsAsync(int limit = 50, int offset = 0)
            => SearchCommissionsAsync(new CommissionFilter(), limit, offset);

        public async Task<PaginatedResult<Commission>> SearchCommissionsAsync(CommissionFilter filter, int limit, int offset)
        {
            var f = new SqlFiltro().Busca(filter.Search, new[] { "c.reference", "e.name" });
            if (filter.EmployeeId.HasValue) f.E("c.employee_id = @EmployeeId", "EmployeeId", filter.EmployeeId.Value);
            // Período da comissão encosta no intervalo pedido
            if (filter.From.HasValue) f.E("c.end_date >= @De", "De", filter.From.Value.Date);
            if (filter.To.HasValue) f.E("c.start_date < @Ate", "Ate", filter.To.Value.Date.AddDays(1));

            var totalCount = await _db.ExecuteScalarAsync<int>($@"
                SELECT COUNT(*)
                FROM commission c
                JOIN employee e ON e.employee_id = c.employee_id
                {f.Where};", f.Params);

            f.Params.Add("Limit", limit);
            f.Params.Add("Offset", offset);
            var sql = $@"
                SELECT {SelectColumns}
                FROM commission c
                JOIN employee e ON e.employee_id = c.employee_id
                {f.Where}
                ORDER BY c.start_date DESC
                LIMIT @Limit OFFSET @Offset;
            ";

            var result = await _db.QueryAsync<Commission, Employee, Commission>(
                sql,
                (commission, employee) =>
                {
                    commission.Employee = employee;
                    return commission;
                },
                f.Params,
                splitOn: "Name"
            );

            return new PaginatedResult<Commission>
            {
                Items = result,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        public async Task<Commission?> GetCommissionByIdAsync(Guid commissionId)
        {
            var sql = $@"
                SELECT {SelectColumns}
                FROM commission c
                JOIN employee e ON e.employee_id = c.employee_id
                WHERE c.commission_id = @Id;
            ";

            var result = await _db.QueryAsync<Commission, Employee, Commission>(
                sql,
                (commission, employee) =>
                {
                    commission.Employee = employee;
                    return commission;
                },
                new { Id = commissionId },
                splitOn: "Name"
            );

            return result.FirstOrDefault();
        }

        public async Task<Commission?> GetOverlappingCommissionAsync(Guid employeeId, DateTime startDate, DateTime endDate)
        {
            var sql = @"
                SELECT
                    c.commission_id AS CommissionId,
                    c.employee_id AS EmployeeId,
                    c.start_date AS StartDate,
                    c.end_date AS EndDate,
                    c.reference AS Reference,
                    c.observation AS Observation,
                    c.commission_rate AS CommissionRate,
                    c.total_sales AS TotalSales,
                    c.commission_value AS CommissionValue,
                    c.created_at AS CreatedAt
                FROM commission c
                WHERE c.employee_id = @EmployeeId
                  AND c.start_date <= @EndDate
                  AND c.end_date >= @StartDate
                LIMIT 1;
            ";

            return await _db.QueryFirstOrDefaultAsync<Commission>(sql, new
            {
                EmployeeId = employeeId,
                StartDate = startDate.Date,
                EndDate = endDate.Date
            });
        }

        public async Task<int> CreateCommissionAsync(Commission commission)
        {
            if (commission.CommissionId == null || commission.CommissionId == Guid.Empty)
                commission.CommissionId = Guid.NewGuid();

            if (commission.CreatedAt == default)
                commission.CreatedAt = BrazilDateTime.Now;

            var sql = @"
                INSERT INTO commission (
                    commission_id, employee_id, start_date, end_date,
                    reference, observation, commission_rate,
                    total_sales, commission_value, created_at
                )
                VALUES (
                    @CommissionId, @EmployeeId, @StartDate, @EndDate,
                    COALESCE(@Reference, LPAD(nextval('commission_reference_seq')::TEXT, 5, '0')), @Observation, @CommissionRate,
                    @TotalSales, @CommissionValue, @CreatedAt
                )
                RETURNING reference;
            ";

            // Parâmetros explícitos: o cast "::" no SQL desliga o filtro de parâmetros do Dapper,
            // que tentaria enviar a navegação Employee.
            commission.Reference = await _db.ExecuteScalarAsync<string>(sql, new
            {
                commission.CommissionId, commission.EmployeeId, commission.StartDate, commission.EndDate,
                commission.Reference, commission.Observation, commission.CommissionRate,
                commission.TotalSales, commission.CommissionValue, commission.CreatedAt
            });
            return 1;
        }

        public async Task<int> DeleteCommissionAsync(Guid commissionId)
        {
            var sql = "DELETE FROM commission WHERE commission_id = @Id;";
            return await _db.ExecuteAsync(sql, new { Id = commissionId });
        }
    }
}
