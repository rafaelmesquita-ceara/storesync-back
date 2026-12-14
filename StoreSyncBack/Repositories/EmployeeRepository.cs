using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class EmployeeRepository : IEmployeeRepository
    {
        private readonly IDbConnection _db;

        public EmployeeRepository(IDbConnection db)
        {
            _db = db;
        }

        public Task<PaginatedResult<Employee>> GetAllEmployeesAsync(int limit = 50, int offset = 0)
            => SearchEmployeesAsync(new EmployeeFilter(), limit, offset);

        public async Task<PaginatedResult<Employee>> SearchEmployeesAsync(EmployeeFilter filter, int limit, int offset)
        {
            var f = new SqlFiltro().Busca(filter.Search, new[] { "e.name" }, new[] { "e.cpf" });
            if (filter.SemUsuario == true)
                f.E(@"NOT EXISTS (SELECT 1 FROM ""user"" u WHERE u.employee_id = e.employee_id)");

            var totalCount = await _db.ExecuteScalarAsync<int>($"SELECT COUNT(*) FROM employee e {f.Where};", f.Params);

            f.Params.Add("Limit", limit);
            f.Params.Add("Offset", offset);
            var result = await _db.QueryAsync<Employee>($@"
                SELECT
                    e.employee_id AS EmployeeId,
                    e.name AS Name,
                    e.cpf AS Cpf,
                    e.role AS Role,
                    e.commission_rate AS CommissionRate,
                    e.daily_goal AS DailyGoal,
                    e.created_at AS CreatedAt
                FROM employee e
                {f.Where}
                ORDER BY e.name
                LIMIT @Limit OFFSET @Offset;", f.Params);

            return new PaginatedResult<Employee>
            {
                Items = result,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        public async Task<Employee?> GetEmployeeByIdAsync(Guid employeeId)
        {
            var sql = @"
                SELECT
                    employee_id AS EmployeeId,
                    name AS Name,
                    cpf AS Cpf,
                    role AS Role,
                    commission_rate AS CommissionRate,
                    daily_goal AS DailyGoal,
                    created_at AS CreatedAt
                FROM employee
                WHERE employee_id = @Id;
            ";
            return await _db.QueryFirstOrDefaultAsync<Employee?>(sql, new { Id = employeeId });
        }

        public async Task<int> CreateEmployeeAsync(Employee employee)
        {
            if (employee.EmployeeId == Guid.Empty)
                employee.EmployeeId = Guid.NewGuid();

            if (employee.CreatedAt == default)
                employee.CreatedAt = BrazilDateTime.Now;

            var sql = @"
                INSERT INTO employee (employee_id, name, cpf, role, commission_rate, daily_goal, created_at)
                VALUES (@EmployeeId, @Name, @Cpf, @Role, @CommissionRate, @DailyGoal, @CreatedAt);
            ";
            var affected = await _db.ExecuteAsync(sql, employee);
            return affected;
        }

        public async Task<int> UpdateEmployeeAsync(Employee employee)
        {
            var sql = @"
                UPDATE employee
                SET
                    name = @Name,
                    cpf = @Cpf,
                    role = @Role,
                    commission_rate = @CommissionRate,
                    daily_goal = @DailyGoal
                WHERE employee_id = @EmployeeId;
            ";
            var affected = await _db.ExecuteAsync(sql, new
            {
                employee.Name,
                employee.Cpf,
                employee.Role,
                employee.CommissionRate,
                employee.DailyGoal,
                employee.EmployeeId
            });
            return affected;
        }

        public async Task<int> DeleteEmployeeAsync(Guid employeeId)
        {
            var sql = "DELETE FROM employee WHERE employee_id = @Id;";
            var affected = await _db.ExecuteAsync(sql, new { Id = employeeId });
            return affected;
        }

        public async Task<DuplicateCheck> FindDuplicateCpfAsync(string digits, Guid? excludeId)
        {
            return await _db.QueryFirstOrDefaultAsync<DuplicateCheck>(@"
                SELECT TRUE AS ""Exists"", employee_id AS Id, name AS Name
                FROM employee
                WHERE regexp_replace(COALESCE(cpf, ''), '\D', '', 'g') = @Valor
                  AND (@ExcludeId::uuid IS NULL OR employee_id <> @ExcludeId::uuid)
                LIMIT 1;", new { Valor = digits, ExcludeId = excludeId }) ?? DuplicateCheck.None;
        }

        public Task<EmployeeDependencies> GetDependenciesAsync(Guid employeeId) =>
            _db.QuerySingleAsync<EmployeeDependencies>(@"
                SELECT
                    (SELECT COUNT(*) FROM sale s WHERE s.employee_id = @Id)::int AS SalesCount,
                    (SELECT COUNT(*) FROM commission c WHERE c.employee_id = @Id)::int AS CommissionsCount,
                    (SELECT u.user_id FROM ""user"" u WHERE u.employee_id = @Id LIMIT 1) AS UserId,
                    (SELECT u.login FROM ""user"" u WHERE u.employee_id = @Id LIMIT 1) AS UserLogin;",
                new { Id = employeeId });
    }
}
