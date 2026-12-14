namespace SharedModels.Interfaces;

// Só backend: perfis, permissões e administração de usuários (o desktop não implementa).

public interface IAccessRepository
{
    Task<IEnumerable<AccessProfile>> GetProfilesAsync();
    Task<AccessProfile?> GetProfileAsync(string profileId);
    Task SavePermissionsAsync(string profileId, IDictionary<string, int> permissions);
    /// <summary>Ativo, perfil e permissões gravadas do usuário. Null se o usuário não existe.</summary>
    Task<UserAccess?> GetUserAccessAsync(Guid userId);
    /// <summary>Quantos admins ativos existem além do usuário informado.</summary>
    Task<int> CountOtherActiveAdminsAsync(Guid userId);
    /// <summary>Usuário já vinculado ao funcionário (Name = login), ignorando excludeUserId.</summary>
    Task<DuplicateCheck> FindUserByEmployeeAsync(Guid employeeId, Guid? excludeUserId);
}

public interface IAccessService
{
    Task<IEnumerable<AccessProfile>> GetProfilesAsync();
    Task<AccessProfile> UpdateProfileAsync(string profileId, AccessProfileUpdate update);
    /// <summary>Acesso efetivo (com cache curto). Null se o usuário não existe mais.</summary>
    Task<UserAccess?> GetUserAccessAsync(Guid userId);
}

/// <summary>Limpa o acesso em cache quando usuário ou perfil muda.</summary>
public interface IAccessCache
{
    void InvalidateUser(Guid userId);
    void InvalidateAll();
}

public interface IUserAdminService
{
    /// <summary>Redefinição de senha pelo admin; derruba as sessões do usuário.</summary>
    Task ResetPasswordAsync(Guid userId, string? newPassword);
}

public interface ISettingsRepository
{
    Task<Dictionary<string, string>> GetAllAsync();
    /// <summary>Grava a chave; valor nulo apaga.</summary>
    Task SetAsync(string key, string? value);
}

public interface ISettingsService
{
    Task<StoreSettings> GetAsync();
    Task<StoreSettings> UpdateAsync(StoreSettings settings);
    Task<int> GetLimiteBaixoAsync();
}
