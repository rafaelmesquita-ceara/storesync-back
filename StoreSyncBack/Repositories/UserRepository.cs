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

        private const string Colunas = @"u.user_id AS UserId, u.login AS Login, u.password AS Password, u.employee_id AS EmployeeId,
                       u.profile_id AS ProfileId, p.name AS ProfileName, u.active AS Active";

        public Task<PaginatedResult<User>> GetAllUsersAsync(int limit = 50, int offset = 0)
            => SearchUsersAsync(new UserFilter(), limit, offset);

        public async Task<PaginatedResult<User>> SearchUsersAsync(UserFilter filter, int limit, int offset)
        {
            var f = new SqlFiltro().Busca(filter.Search, new[] { "u.login", "e.name" });
            if (filter.Profile != null) f.E("u.profile_id = @Profile", "Profile", filter.Profile);
            if (filter.Active.HasValue) f.E("u.active = @Active", "Active", filter.Active.Value);
            var totalCount = await _db.ExecuteScalarAsync<int>($@"
                SELECT COUNT(*)
                FROM ""user"" u
                LEFT JOIN employee e ON e.employee_id = u.employee_id
                {f.Where};", f.Params);

            f.Params.Add("Limit", limit);
            f.Params.Add("Offset", offset);
            var sql = $@"
                SELECT u.user_id AS UserId, u.login AS Login, u.password AS Password, u.employee_id AS EmployeeId,
                       u.profile_id AS ProfileId, p.name AS ProfileName, u.active AS Active,
                       e.employee_id AS EmployeeId, e.name AS Name, e.cpf AS Cpf, e.role AS Role,
                       e.commission_rate AS CommissionRate, e.created_at AS CreatedAt
                FROM ""user"" u
                LEFT JOIN employee e ON e.employee_id = u.employee_id
                LEFT JOIN access_profile p ON p.profile_id = u.profile_id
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
            var sql = $@"SELECT {Colunas}
                        FROM ""user"" u
                        LEFT JOIN access_profile p ON p.profile_id = u.profile_id
                        WHERE u.user_id = @Id;";
            return await _db.QueryFirstOrDefaultAsync<User?>(sql, new { Id = userId });
        }

        public async Task<User?> Login(UserLoginDto userLoginDto)
        {
            var sql = $@"SELECT {Colunas}
                        FROM ""user"" u
                        LEFT JOIN access_profile p ON p.profile_id = u.profile_id
                        WHERE u.login = @Login;";
            return await _db.QueryFirstOrDefaultAsync<User?>(sql, new { Login = userLoginDto.Login });
        }

        public async Task<int> CreateUserAsync(User user)
        {
            if (user.UserId == Guid.Empty)
                user.UserId = Guid.NewGuid();

            var sql = @"
                INSERT INTO ""user"" (user_id, login, password, employee_id, profile_id, active)
                VALUES (@UserId, @Login, @Password, @EmployeeId, COALESCE(@ProfileId, 'gerente'), COALESCE(@Active, TRUE));
            ";
            var affected = await _db.ExecuteAsync(sql, new
            {
                user.UserId,
                user.Login,
                user.Password,
                EmployeeId = user.EmployeeId,
                user.ProfileId,
                user.Active
            });
            return affected;
        }

        public async Task<int> UpdateUserAsync(User user)
        {
            var sql = @"
                UPDATE ""user""
                SET login = @Login, password = @Password, employee_id = @EmployeeId,
                    profile_id = COALESCE(@ProfileId, profile_id), active = COALESCE(@Active, active)
                WHERE user_id = @UserId;
            ";
            var affected = await _db.ExecuteAsync(sql, new
            {
                user.Login,
                user.Password,
                EmployeeId = user.EmployeeId,
                user.ProfileId,
                user.Active,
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
