namespace SharedModels.Interfaces;

public interface IRefreshTokenRepository
{
    Task CreateAsync(RefreshToken token);
    Task<RefreshToken?> GetByHashAsync(string tokenHash);
    Task<int> RevokeAsync(Guid refreshTokenId, Guid? replacedById);
    Task<int> RevokeAllForUserAsync(Guid userId);
}
