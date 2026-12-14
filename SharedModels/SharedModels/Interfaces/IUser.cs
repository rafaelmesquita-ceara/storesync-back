namespace SharedModels.Interfaces;

public interface IUserRepository
{
    Task<DuplicateCheck> FindDuplicateLoginAsync(string login, Guid? excludeId);
    Task<PaginatedResult<User>> SearchUsersAsync(UserFilter filter, int limit, int offset);
    Task<PaginatedResult<User>> GetAllUsersAsync(int limit = 50, int offset = 0);
    Task<User?> GetUserByIdAsync(Guid userId);
    Task<User?> Login(UserLoginDto userLoginDto);
    Task<int> CreateUserAsync(User user);
    Task<int> UpdateUserAsync(User user);
    Task<int> DeleteUserAsync(Guid userId);
}

public interface IUserService
{
    Task<PaginatedResult<User>> GetAllUsersAsync(int limit = 50, int offset = 0);
    Task<User?> GetUserByIdAsync(Guid userId);
    Task<User?> Login(UserLoginDto userLoginDto);
    Task<int> CreateUserAsync(User user);
    Task<int> UpdateUserAsync(User user);
    Task<int> DeleteUserAsync(Guid userId);
    Task<bool> ChangeUserPasswordAsync(UserChangePasswordDto userLoginDto);
}

/// <summary>Sessões longas do app (refresh token). Separado de IUserService porque o desktop implementa aquela interface.</summary>
public interface IUserSessionService
{
    /// <summary>Troca um refresh token válido por um novo par (JWT + refresh). Null se inválido, expirado ou revogado.</summary>
    Task<User?> RefreshAsync(string refreshToken);
    Task LogoutAsync(string refreshToken);
}
