namespace SharedModels;

/// <summary>
/// Sessão de longa duração do app. Guarda só o hash SHA-256 do token; o valor puro existe apenas no aparelho.
/// Datas em UTC (expiração de token não depende do fuso da loja).
/// </summary>
public class RefreshToken
{
    public Guid RefreshTokenId { get; set; }
    public Guid UserId { get; set; }
    public string TokenHash { get; set; } = string.Empty;
    public DateTime ExpiresAt { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? RevokedAt { get; set; }
    public Guid? ReplacedById { get; set; }
}

public class RefreshTokenRequest
{
    public string? RefreshToken { get; set; }
}
