using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using FluentAssertions;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Abstractions;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.AspNetCore.Routing;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Auth;
using StoreSyncBack.Errors;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Auth
{
    public class PermissaoFilterTests
    {
        private readonly Mock<IAccessService> _access = new();
        private readonly Guid _userId = Guid.NewGuid();
        private readonly PermissaoFilter _filter;

        public PermissaoFilterTests()
        {
            _filter = new PermissaoFilter(_access.Object);
            _access.Setup(a => a.GetProfilesAsync()).ReturnsAsync(new[]
            {
                new AccessProfile { ProfileId = AccessProfiles.Admin, Name = "Dono · admin", Permissions = AccessModules.Todos.ToDictionary(m => m, _ => 2) },
                new AccessProfile { ProfileId = AccessProfiles.Gerente, Name = "Gerente", Permissions = AccessModules.Todos.ToDictionary(m => m, m => m == AccessModules.Usuarios ? 0 : 2) },
                new AccessProfile { ProfileId = AccessProfiles.Vendedor, Name = "Vendedor", Permissions = new() { [AccessModules.Caixa] = 1 } }
            });
        }

        private void Acesso(string perfil, bool ativo = true, Dictionary<string, int>? p = null) =>
            _access.Setup(a => a.GetUserAccessAsync(_userId)).ReturnsAsync(new UserAccess
            {
                UserId = _userId, Active = ativo, ProfileId = perfil,
                ProfileName = perfil == AccessProfiles.Vendedor ? "Vendedor" : perfil,
                Permissions = p ?? new()
            });

        private AuthorizationFilterContext Contexto(string metodo, params object[] metadata)
        {
            var http = new DefaultHttpContext();
            http.Request.Method = metodo;
            http.User = new ClaimsPrincipal(new ClaimsIdentity(new[] { new Claim(JwtRegisteredClaimNames.Sub, _userId.ToString()) }, "test"));
            var action = new ActionDescriptor { EndpointMetadata = metadata.ToList() };
            return new AuthorizationFilterContext(new ActionContext(http, new RouteData(), action), new List<IFilterMetadata>());
        }

        private static ApiError Erro(AuthorizationFilterContext ctx) => ctx.Result.Should().BeOfType<ApiErrorResult>().Subject.Error;

        [Fact]
        public async Task Get_ComNivelVer_Passa()
        {
            Acesso(AccessProfiles.Vendedor, p: new() { [AccessModules.Caixa] = AccessLevel.Ver });
            var ctx = Contexto("GET", new ModuloAttribute(AccessModules.Caixa));

            await _filter.OnAuthorizationAsync(ctx);

            ctx.Result.Should().BeNull();
            ctx.HttpContext.Items[typeof(UserAccess)].Should().NotBeNull();
        }

        [Fact]
        public async Task Post_ComNivelVer_Retorna403ComMotivoEQuemPode()
        {
            Acesso(AccessProfiles.Vendedor, p: new() { [AccessModules.Caixa] = AccessLevel.Ver });
            var ctx = Contexto("POST", new ModuloAttribute(AccessModules.Caixa));

            await _filter.OnAuthorizationAsync(ctx);

            var erro = Erro(ctx);
            erro.Status.Should().Be(403);
            erro.Code.Should().Be("forbidden");
            erro.Message.Should().Contain("Vendedor").And.Contain("Caixa");
            erro.Extensions["module"].Should().Be(AccessModules.Caixa);
            erro.Extensions["required"].Should().Be(AccessLevel.Tudo);
            erro.Extensions["level"].Should().Be(AccessLevel.Ver);
            ((IEnumerable<string>)erro.Extensions["allowedProfiles"]!).Should().Equal("Dono · admin", "Gerente");
        }

        [Fact]
        public async Task Get_SemAcessoAoModulo_Retorna403()
        {
            Acesso(AccessProfiles.Vendedor);
            var ctx = Contexto("GET", new ModuloAttribute(AccessModules.Financeiro));

            await _filter.OnAuthorizationAsync(ctx);

            Erro(ctx).Status.Should().Be(403);
        }

        [Fact]
        public async Task ModuloNaAcao_PrevaleceSobreODoController()
        {
            // EndpointMetadata vem do controller para a ação: o último é o mais específico.
            Acesso(AccessProfiles.Vendedor, p: new() { [AccessModules.Vendas] = AccessLevel.Tudo });
            var ctx = Contexto("GET", new ModuloAttribute(AccessModules.Caixa), new ModuloAttribute(AccessModules.Vendas));

            await _filter.OnAuthorizationAsync(ctx);

            ctx.Result.Should().BeNull();
        }

        [Fact]
        public async Task NivelExplicito_PrevaleceSobreOMetodo()
        {
            Acesso(AccessProfiles.Vendedor, p: new() { [AccessModules.Cadastros] = AccessLevel.Ver });
            var ctx = Contexto("POST", new ModuloAttribute(AccessModules.Cadastros), new NivelAttribute(AccessLevel.Ver));

            await _filter.OnAuthorizationAsync(ctx);

            ctx.Result.Should().BeNull();
        }

        [Fact]
        public async Task UsuarioInativo_Retorna401UserInactive()
        {
            Acesso(AccessProfiles.Gerente, ativo: false);
            var ctx = Contexto("GET");

            await _filter.OnAuthorizationAsync(ctx);

            var erro = Erro(ctx);
            erro.Status.Should().Be(401);
            erro.Code.Should().Be("user_inactive");
        }

        [Fact]
        public async Task UsuarioRemovido_Retorna401()
        {
            _access.Setup(a => a.GetUserAccessAsync(_userId)).ReturnsAsync((UserAccess?)null);
            var ctx = Contexto("GET");

            await _filter.OnAuthorizationAsync(ctx);

            Erro(ctx).Status.Should().Be(401);
        }

        [Fact]
        public async Task ApenasAdmin_Gerente_Retorna403AdminOnly()
        {
            Acesso(AccessProfiles.Gerente);
            var ctx = Contexto("POST", new ApenasAdminAttribute());

            await _filter.OnAuthorizationAsync(ctx);

            var erro = Erro(ctx);
            erro.Status.Should().Be(403);
            erro.Code.Should().Be("admin_only");
        }

        [Fact]
        public async Task ApenasAdmin_Admin_Passa()
        {
            Acesso(AccessProfiles.Admin);
            var ctx = Contexto("DELETE", new ApenasAdminAttribute());

            await _filter.OnAuthorizationAsync(ctx);

            ctx.Result.Should().BeNull();
        }

        [Fact]
        public async Task AllowAnonymous_NaoConsultaAcesso()
        {
            var ctx = Contexto("POST", new AllowAnonymousAttribute(), new ModuloAttribute(AccessModules.Vendas));

            await _filter.OnAuthorizationAsync(ctx);

            ctx.Result.Should().BeNull();
            _access.Verify(a => a.GetUserAccessAsync(It.IsAny<Guid>()), Times.Never);
        }

        [Fact]
        public async Task SemUsuarioNoToken_NaoFazNada()
        {
            var ctx = Contexto("GET", new ModuloAttribute(AccessModules.Vendas));
            ctx.HttpContext.User = new ClaimsPrincipal(new ClaimsIdentity());

            await _filter.OnAuthorizationAsync(ctx);

            ctx.Result.Should().BeNull();
        }
    }
}
