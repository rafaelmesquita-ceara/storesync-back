using Microsoft.Extensions.Caching.Memory;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    /// <summary>
    /// Perfis de acesso (Dono/admin, Gerente, Vendedor) e o acesso efetivo de cada usuário.
    /// O acesso fica em cache por pouco tempo: é consultado em toda requisição autenticada.
    /// </summary>
    public class AccessService : IAccessService, IAccessCache
    {
        private static readonly TimeSpan Validade = TimeSpan.FromSeconds(30);
        // Trocar a versão invalida todas as entradas de uma vez (perfil alterado).
        private static int _versao;

        private readonly IAccessRepository _repo;
        private readonly IMemoryCache _cache;

        public AccessService(IAccessRepository repo, IMemoryCache cache)
        {
            _repo = repo;
            _cache = cache;
        }

        public async Task<IEnumerable<AccessProfile>> GetProfilesAsync()
        {
            var perfis = await _repo.GetProfilesAsync();
            return perfis.Select(Completar).OrderBy(p => p.SortOrder).ToList();
        }

        public async Task<AccessProfile> UpdateProfileAsync(string profileId, AccessProfileUpdate update)
        {
            var perfil = await _repo.GetProfileAsync(profileId)
                ?? throw new KeyNotFoundException("Perfil não encontrado.");

            if (perfil.Fixed)
                throw new BusinessException("profile_fixed",
                    $"O perfil {perfil.Name} tem acesso a tudo e não pode ser alterado.").With("profileId", perfil.ProfileId);

            if (update?.Permissions is not { Count: > 0 })
                throw new ArgumentException("Informe as permissões do perfil.", "permissions");

            foreach (var (modulo, nivel) in update.Permissions)
            {
                if (!AccessModules.Todos.Contains(modulo))
                    throw new ArgumentException(
                        $"Módulo inválido: {modulo}. Use: {string.Join(", ", AccessModules.Todos)}.", "permissions");
                if (nivel is < AccessLevel.Nada or > AccessLevel.Tudo)
                    throw new ArgumentException(
                        $"Nível inválido em {AccessModules.Nome(modulo)}: use 0 (Nada), 1 (Ver) ou 2 (Tudo).", "permissions");
                if (modulo == AccessModules.Usuarios && nivel > AccessLevel.Ver)
                    throw new ArgumentException(
                        $"Só o Dono gerencia usuários: em {AccessModules.Nome(modulo)} o perfil {perfil.Name} pode no máximo Ver.", "permissions");
            }

            await _repo.SavePermissionsAsync(perfil.ProfileId, update.Permissions);
            InvalidateAll();

            var atualizado = await _repo.GetProfileAsync(perfil.ProfileId) ?? perfil;
            return Completar(atualizado);
        }

        public async Task<UserAccess?> GetUserAccessAsync(Guid userId)
        {
            var chave = Chave(userId);
            if (_cache.TryGetValue(chave, out UserAccess? emCache))
                return emCache;

            var acesso = await _repo.GetUserAccessAsync(userId);
            if (acesso != null)
                acesso.Permissions = Normalizar(acesso.ProfileId, acesso.Permissions);

            _cache.Set(chave, acesso, Validade);
            return acesso;
        }

        public void InvalidateUser(Guid userId) => _cache.Remove(Chave(userId));

        public void InvalidateAll() => Interlocked.Increment(ref _versao);

        private static string Chave(Guid userId) => $"acesso:{Volatile.Read(ref _versao)}:{userId}";

        private static AccessProfile Completar(AccessProfile perfil)
        {
            perfil.Permissions = Normalizar(perfil.ProfileId, perfil.Permissions);
            return perfil;
        }

        /// <summary>Todos os módulos presentes; admin sempre Tudo.</summary>
        private static Dictionary<string, int> Normalizar(string profileId, IDictionary<string, int>? gravadas) =>
            AccessModules.Todos.ToDictionary(m => m, m =>
                profileId == AccessProfiles.Admin
                    ? AccessLevel.Tudo
                    : gravadas != null && gravadas.TryGetValue(m, out var n) ? n : AccessLevel.Nada);
    }
}
