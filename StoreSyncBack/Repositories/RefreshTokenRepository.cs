using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class RefreshTokenRepository : IRefreshTokenRepository
    {
        private readonly IDbConnection _db;

        public RefreshTokenRepository(IDbConnection db)
        {
            _db = db;
        }

        public async Task CreateAsync(RefreshToken token)
        {
            var sql = @"
                INSERT INTO refresh_token (refresh_token_id, user_id, token_hash, expires_at, created_at)
                VALUES (@RefreshTokenId, @UserId, @TokenHash, @ExpiresAt, @CreatedAt);
            ";
            await _db.ExecuteAsync(sql, token);
        }

        public async Task<RefreshToken?> GetByHashAsync(string tokenHash)
        {
            var sql = @"
                SELECT
                    refresh_token_id AS RefreshTokenId,
                    user_id          AS UserId,
                    token_hash       AS TokenHash,
                    expires_at       AS ExpiresAt,
                    created_at       AS CreatedAt,
                    revoked_at       AS RevokedAt,
                    replaced_by_id   AS ReplacedById
                FROM refresh_token
                WHERE token_hash = @TokenHash;
            ";
            return await _db.QueryFirstOrDefaultAsync<RefreshToken>(sql, new { TokenHash = tokenHash });
        }

        public async Task<int> RevokeAsync(Guid refreshTokenId, Guid? replacedById)
        {
            var sql = @"
                UPDATE refresh_token
                SET revoked_at = NOW(),
                    replaced_by_id = @ReplacedById
                WHERE refresh_token_id = @Id AND revoked_at IS NULL;
            ";
            return await _db.ExecuteAsync(sql, new { Id = refreshTokenId, ReplacedById = replacedById });
        }

        public async Task<int> RevokeAllForUserAsync(Guid userId)
        {
            var sql = @"
                UPDATE refresh_token
                SET revoked_at = NOW()
                WHERE user_id = @UserId AND revoked_at IS NULL;
            ";
            return await _db.ExecuteAsync(sql, new { UserId = userId });
        }
    }
}
