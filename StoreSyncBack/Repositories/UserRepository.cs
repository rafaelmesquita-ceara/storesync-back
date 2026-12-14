using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class UserRepository : IUserRepository
    {
        private readonly IDbConnection _db;

        public UserRepository(IDbConnection db)
        {
            _db = db;
        }

        public Task<PaginatedResult<User>> GetAllUsersAsync(int limit = 50, int offset = 0)
            => SearchUsersAsync(new UserFilter(), limit, offset);

        public async Task<PaginatedResult<User>> SearchUsersAsync(UserFilter filter, int limit, int offset)
        {
            var f = new SqlFiltro().Busca(filter.Search, new[] { "u.login", "e.name" });
            var totalCount = await _db.ExecuteScalarAsync<int>($@"
                SELECT COUNT(*)
                FROM ""user"" u
                LEFT JOIN employee e ON e.employee_id = u.employee_id
                {f.Where};", f.Params);

            f.Params.Add("Limit", limit);
            f.Params.Add("Offset", offset);
            var sql = $@"
                SELECT u.user_id AS UserId, u.login AS Login, u.password AS Password, u.employee_id AS EmployeeId,
                       e.employee_id AS EmployeeId, e.name AS Name, e.cpf AS Cpf, e.role AS Role,
                       e.commission_rate AS CommissionRate, e.created_at AS CreatedAt
                FROM ""user"" u
                LEFT JOIN employee e ON e.employee_id = u.employee_id
                {f.Where}
                ORDER BY u.login
                LIMIT @Limit OFFSET @Offset;";

            var result = await _db.QueryAsync<User, Employee, User>(
                sql,
                (user, employee) =>
                {
                    user.Employee = employee;
                    return user;
                },
                f.Params,
                splitOn: "EmployeeId");

            return new PaginatedResult<User>
            {
                Items = result,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        public async Task<User?> GetUserByIdAsync(Guid userId)
        {
            var sql = @"SELECT user_id AS UserId, login AS Login, password AS Password, employee_id AS EmployeeId
                        FROM ""user""
                        WHERE user_id = @Id;";
            return await _db.QueryFirstOrDefaultAsync<User?>(sql, new { Id = userId });
        }

        public async Task<User?> Login(UserLoginDto userLoginDto)
        {
            var sql = @"SELECT user_id AS UserId, login AS Login, password AS Password, employee_id AS EmployeeId
                        FROM ""user""
                        WHERE login = @Login;";
            return await _db.QueryFirstOrDefaultAsync<User?>(sql, new { Login = userLoginDto.Login });
        }

        public async Task<int> CreateUserAsync(User user)
        {
            if (user.UserId == Guid.Empty)
                user.UserId = Guid.NewGuid();

            var sql = @"
                INSERT INTO ""user"" (user_id, login, password, employee_id)
                VALUES (@UserId, @Login, @Password, @EmployeeId);
            ";
            var affected = await _db.ExecuteAsync(sql, new
            {
                user.UserId,
                user.Login,
                user.Password,
                EmployeeId = user.EmployeeId
            });
            return affected;
        }

        public async Task<int> UpdateUserAsync(User user)
        {
            var sql = @"
                UPDATE ""user""
                SET login = @Login, password = @Password, employee_id = @EmployeeId
                WHERE user_id = @UserId;
            ";
            var affected = await _db.ExecuteAsync(sql, new
            {
                user.Login,
                user.Password,
                EmployeeId = user.EmployeeId,
                user.UserId
            });
            return affected;
        }

        public async Task<int> DeleteUserAsync(Guid userId)
        {
            var sql = @"DELETE FROM ""user"" WHERE user_id = @Id;";
            var affected = await _db.ExecuteAsync(sql, new { Id = userId });
            return affected;
        }

        public async Task<DuplicateCheck> FindDuplicateLoginAsync(string login, Guid? excludeId)
        {
            return await _db.QueryFirstOrDefaultAsync<DuplicateCheck>(@"
                SELECT TRUE AS ""Exists"", user_id AS Id, login AS Name
                FROM ""user""
                WHERE lower(login) = lower(@Valor)
                  AND (@ExcludeId::uuid IS NULL OR user_id <> @ExcludeId::uuid)
                LIMIT 1;", new { Valor = login, ExcludeId = excludeId }) ?? DuplicateCheck.None;
        }
    }
}
