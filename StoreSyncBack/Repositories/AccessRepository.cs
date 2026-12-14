using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class AccessRepository : IAccessRepository
    {
        private readonly IDbConnection _db;

        public AccessRepository(IDbConnection db)
        {
            _db = db;
        }

        private sealed class PermissaoRow
        {
            public string ProfileId { get; set; } = string.Empty;
            public string Module { get; set; } = string.Empty;
            public int Level { get; set; }
        }

        private const string ColunasPerfil = @"
            profile_id  AS ProfileId,
            name        AS Name,
            description AS Description,
            is_fixed    AS Fixed,
            sort_order  AS SortOrder";

        public async Task<IEnumerable<AccessProfile>> GetProfilesAsync()
        {
            var perfis = (await _db.QueryAsync<AccessProfile>(
                $"SELECT {ColunasPerfil} FROM access_profile ORDER BY sort_order;")).ToList();
            var permissoes = await _db.QueryAsync<PermissaoRow>(
                "SELECT profile_id AS ProfileId, module AS Module, level::int AS Level FROM access_profile_permission;");

            foreach (var p in perfis)
                p.Permissions = permissoes.Where(r => r.ProfileId == p.ProfileId).ToDictionary(r => r.Module, r => r.Level);
            return perfis;
        }

        public async Task<AccessProfile?> GetProfileAsync(string profileId)
        {
            var perfil = await _db.QueryFirstOrDefaultAsync<AccessProfile>(
                $"SELECT {ColunasPerfil} FROM access_profile WHERE profile_id = @Id;", new { Id = profileId });
            if (perfil != null)
                perfil.Permissions = await PermissoesAsync(perfil.ProfileId);
            return perfil;
        }

        public async Task SavePermissionsAsync(string profileId, IDictionary<string, int> permissions)
        {
            await _db.ExecuteAsync(@"
                INSERT INTO access_profile_permission (profile_id, module, level)
                SELECT @ProfileId, t.module, t.level
                FROM unnest(@Modules, @Levels) AS t(module, level)
                ON CONFLICT (profile_id, module) DO UPDATE SET level = EXCLUDED.level;",
                new { ProfileId = profileId, Modules = permissions.Keys.ToArray(), Levels = permissions.Values.ToArray() });
        }

        public async Task<UserAccess?> GetUserAccessAsync(Guid userId)
        {
            var acesso = await _db.QueryFirstOrDefaultAsync<UserAccess>(@"
                SELECT u.user_id AS UserId, u.active AS Active, u.profile_id AS ProfileId, p.name AS ProfileName
                FROM ""user"" u
                JOIN access_profile p ON p.profile_id = u.profile_id
                WHERE u.user_id = @Id;", new { Id = userId });
            if (acesso != null)
                acesso.Permissions = await PermissoesAsync(acesso.ProfileId);
            return acesso;
        }

        public Task<int> CountOtherActiveAdminsAsync(Guid userId) =>
            _db.ExecuteScalarAsync<int>(@"
                SELECT COUNT(*)::int FROM ""user""
                WHERE profile_id = @Admin AND active AND user_id <> @Id;",
                new { Admin = AccessProfiles.Admin, Id = userId });

        public async Task<DuplicateCheck> FindUserByEmployeeAsync(Guid employeeId, Guid? excludeUserId)
        {
            return await _db.QueryFirstOrDefaultAsync<DuplicateCheck>(@"
                SELECT TRUE AS ""Exists"", user_id AS Id, login AS Name
                FROM ""user""
                WHERE employee_id = @EmployeeId
                  AND (@ExcludeId::uuid IS NULL OR user_id <> @ExcludeId::uuid)
                LIMIT 1;", new { EmployeeId = employeeId, ExcludeId = excludeUserId }) ?? DuplicateCheck.None;
        }

        private async Task<Dictionary<string, int>> PermissoesAsync(string profileId)
        {
            var linhas = await _db.QueryAsync<PermissaoRow>(@"
                SELECT profile_id AS ProfileId, module AS Module, level::int AS Level
                FROM access_profile_permission WHERE profile_id = @Id;", new { Id = profileId });
            return linhas.ToDictionary(r => r.Module, r => r.Level);
        }
    }
}
