using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc.Filters;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Auth
{
    /// <summary>Módulo do controller ou da ação (o da ação prevalece). GET/HEAD exigem Ver; o resto, Tudo.</summary>
    [AttributeUsage(AttributeTargets.Class | AttributeTargets.Method)]
    public sealed class ModuloAttribute : Attribute
    {
        public string Modulo { get; }
        public ModuloAttribute(string modulo) => Modulo = modulo;
    }

    /// <summary>Nível exigido explícito, quando o método HTTP não diz (ex.: POST que só consulta).</summary>
    [AttributeUsage(AttributeTargets.Method)]
    public sealed class NivelAttribute : Attribute
    {
        public int Nivel { get; }
        public NivelAttribute(int nivel) => Nivel = nivel;
    }

    /// <summary>Só o perfil Dono/admin (gerenciar usuários e perfis).</summary>
    [AttributeUsage(AttributeTargets.Class | AttributeTargets.Method)]
    public sealed class ApenasAdminAttribute : Attribute { }

    /// <summary>
    /// Em toda requisição autenticada: confere se o usuário segue ativo e se o perfil dele tem o nível
    /// exigido no módulo. O acesso fica em HttpContext.Items[typeof(UserAccess)] para o controller.
    /// </summary>
    public class PermissaoFilter : IAsyncAuthorizationFilter
    {
        private readonly IAccessService _access;

        public PermissaoFilter(IAccessService access)
        {
            _access = access;
        }

        public async Task OnAuthorizationAsync(AuthorizationFilterContext context)
        {
            var metadata = context.ActionDescriptor.EndpointMetadata;
            if (metadata.OfType<IAllowAnonymous>().Any())
                return;

            var userId = context.HttpContext.User.GetUserId();
            if (userId == null)
                return; // sem token: quem responde é a autenticação

            var acesso = await _access.GetUserAccessAsync(userId.Value);
            if (acesso is not { Active: true })
            {
                context.Result = new ApiErrorResult(new ApiError(401, "user_inactive",
                    "Seu acesso foi desativado ou removido. Fale com o administrador."));
                return;
            }
            context.HttpContext.Items[typeof(UserAccess)] = acesso;

            if (metadata.OfType<ApenasAdminAttribute>().Any() && !acesso.IsAdmin)
            {
                context.Result = new ApiErrorResult(new ApiError(403, "admin_only",
                        $"Só o Dono gerencia usuários e perfis. Seu perfil é {acesso.ProfileName}.")
                    .With("profile", acesso.ProfileId));
                return;
            }

            var modulo = metadata.OfType<ModuloAttribute>().LastOrDefault()?.Modulo;
            if (modulo == null)
                return;

            var metodo = context.HttpContext.Request.Method;
            var exigido = metadata.OfType<NivelAttribute>().LastOrDefault()?.Nivel
                          ?? (HttpMethods.IsGet(metodo) || HttpMethods.IsHead(metodo) ? AccessLevel.Ver : AccessLevel.Tudo);
            var nivel = acesso.Nivel(modulo);
            if (nivel >= exigido)
                return;

            var quemPode = (await _access.GetProfilesAsync())
                .Where(p => p.Permissions.TryGetValue(modulo, out var n) && n >= exigido)
                .Select(p => p.Name)
                .ToList();

            var nome = AccessModules.Nome(modulo);
            var motivo = nivel == AccessLevel.Ver
                ? $"Seu perfil ({acesso.ProfileName}) pode ver {nome}, mas não alterar."
                : $"Seu perfil ({acesso.ProfileName}) não tem acesso a {nome}.";
            if (quemPode.Count > 0)
                motivo += $" Peça a quem tem perfil {string.Join(" ou ", quemPode)}.";

            context.Result = new ApiErrorResult(new ApiError(403, "forbidden", motivo)
                .With("module", modulo)
                .With("required", exigido)
                .With("level", nivel)
                .With("profile", acesso.ProfileId)
                .With("allowedProfiles", quemPode));
        }
    }
}
