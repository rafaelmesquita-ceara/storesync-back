using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;

namespace StoreSyncBack.Auth
{
    public static class Policies
    {
        /// <summary>Perfil Dono (claim Role = "admin"). As rotas usam [ApenasAdmin], que confere o perfil atual no banco.</summary>
        public const string Admin = "Admin";

        public const string AdminRole = "admin";
    }

    public static class ClaimsPrincipalExtensions
    {
        /// <summary>Id do usuário logado (claim "sub", que o JwtBearer pode mapear para NameIdentifier).</summary>
        public static Guid? GetUserId(this ClaimsPrincipal principal)
        {
            var value = principal.FindFirst(JwtRegisteredClaimNames.Sub)?.Value
                        ?? principal.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            return Guid.TryParse(value, out var id) ? id : null;
        }

        public static string? GetRole(this ClaimsPrincipal principal) =>
            principal.FindFirst(ClaimTypes.Role)?.Value ?? principal.FindFirst("role")?.Value;

        public static bool IsAdmin(this ClaimsPrincipal principal) =>
            string.Equals(principal.GetRole(), Policies.AdminRole, StringComparison.OrdinalIgnoreCase);
    }
}
