using FluentAssertions;
using Microsoft.Extensions.Caching.Memory;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;
using StoreSyncBack.Services;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    public class AcessoServiceTests
    {
        private readonly Mock<IAccessRepository> _repo = new();
        private readonly AccessService _service;

        public AcessoServiceTests()
        {
            _service = new AccessService(_repo.Object, new MemoryCache(new MemoryCacheOptions()));
        }

        private static AccessProfile Perfil(string id, bool fixo = false, Dictionary<string, int>? p = null) => new()
        {
            ProfileId = id,
            Name = id switch { AccessProfiles.Admin => "Dono · admin", AccessProfiles.Gerente => "Gerente", _ => "Vendedor" },
            Fixed = fixo,
            Permissions = p ?? new()
        };

        #region Perfis

        [Fact]
        public async Task GetProfilesAsync_ModuloSemRegistro_VemComoNada()
        {
            _repo.Setup(r => r.GetProfilesAsync()).ReturnsAsync(new[]
            {
                Perfil(AccessProfiles.Vendedor, p: new() { [AccessModules.Vendas] = 2 })
            });

            var perfis = (await _service.GetProfilesAsync()).ToList();

            perfis[0].Permissions.Should().HaveCount(AccessModules.Todos.Length);
            perfis[0].Permissions[AccessModules.Vendas].Should().Be(AccessLevel.Tudo);
            perfis[0].Permissions[AccessModules.Financeiro].Should().Be(AccessLevel.Nada);
        }

        [Fact]
        public async Task GetProfilesAsync_Admin_SempreTudo()
        {
            _repo.Setup(r => r.GetProfilesAsync()).ReturnsAsync(new[]
            {
                Perfil(AccessProfiles.Admin, fixo: true, p: new() { [AccessModules.Usuarios] = 0 })
            });

            var admin = (await _service.GetProfilesAsync()).Single();

            admin.Permissions.Values.Should().OnlyContain(n => n == AccessLevel.Tudo);
        }

        [Fact]
        public async Task UpdateProfileAsync_PerfilFixo_LancaProfileFixed()
        {
            _repo.Setup(r => r.GetProfileAsync(AccessProfiles.Admin)).ReturnsAsync(Perfil(AccessProfiles.Admin, fixo: true));

            var ex = await Assert.ThrowsAsync<BusinessException>(() => _service.UpdateProfileAsync(AccessProfiles.Admin,
                new AccessProfileUpdate { Permissions = new() { [AccessModules.Vendas] = 1 } }));

            ex.Code.Should().Be("profile_fixed");
            _repo.Verify(r => r.SavePermissionsAsync(It.IsAny<string>(), It.IsAny<IDictionary<string, int>>()), Times.Never);
        }

        [Fact]
        public async Task UpdateProfileAsync_PerfilInexistente_LancaKeyNotFound()
        {
            _repo.Setup(r => r.GetProfileAsync("caixa")).ReturnsAsync((AccessProfile?)null);

            await Assert.ThrowsAsync<KeyNotFoundException>(() => _service.UpdateProfileAsync("caixa",
                new AccessProfileUpdate { Permissions = new() { [AccessModules.Vendas] = 1 } }));
        }

        [Theory]
        [InlineData("estoque", 1)]
        [InlineData(AccessModules.Vendas, 3)]
        [InlineData(AccessModules.Vendas, -1)]
        public async Task UpdateProfileAsync_ModuloOuNivelInvalido_LancaArgumentException(string modulo, int nivel)
        {
            _repo.Setup(r => r.GetProfileAsync(AccessProfiles.Gerente)).ReturnsAsync(Perfil(AccessProfiles.Gerente));

            var ex = await Assert.ThrowsAsync<ArgumentException>(() => _service.UpdateProfileAsync(AccessProfiles.Gerente,
                new AccessProfileUpdate { Permissions = new() { [modulo] = nivel } }));

            ex.ParamName.Should().Be("permissions");
        }

        [Fact]
        public async Task UpdateProfileAsync_SemPermissoes_LancaArgumentException()
        {
            _repo.Setup(r => r.GetProfileAsync(AccessProfiles.Gerente)).ReturnsAsync(Perfil(AccessProfiles.Gerente));

            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.UpdateProfileAsync(AccessProfiles.Gerente, new AccessProfileUpdate()));

            ex.ParamName.Should().Be("permissions");
        }

        [Fact]
        public async Task UpdateProfileAsync_UsuariosTudoParaNaoAdmin_LancaArgumentException()
        {
            // Só o dono gerencia usuários: para os outros perfis, "Usuários e perfis" vai no máximo até Ver.
            _repo.Setup(r => r.GetProfileAsync(AccessProfiles.Gerente)).ReturnsAsync(Perfil(AccessProfiles.Gerente));

            var ex = await Assert.ThrowsAsync<ArgumentException>(() => _service.UpdateProfileAsync(AccessProfiles.Gerente,
                new AccessProfileUpdate { Permissions = new() { [AccessModules.Usuarios] = AccessLevel.Tudo } }));

            ex.ParamName.Should().Be("permissions");
            ex.Message.Should().Contain("Usuários e perfis");
        }

        [Fact]
        public async Task UpdateProfileAsync_Valido_SalvaERetornaPerfilAtualizado()
        {
            var novo = new Dictionary<string, int> { [AccessModules.Caixa] = 2, [AccessModules.Financeiro] = 1 };
            _repo.SetupSequence(r => r.GetProfileAsync(AccessProfiles.Vendedor))
                .ReturnsAsync(Perfil(AccessProfiles.Vendedor))
                .ReturnsAsync(Perfil(AccessProfiles.Vendedor, p: novo));

            var perfil = await _service.UpdateProfileAsync(AccessProfiles.Vendedor, new AccessProfileUpdate { Permissions = novo });

            _repo.Verify(r => r.SavePermissionsAsync(AccessProfiles.Vendedor,
                It.Is<IDictionary<string, int>>(d => d[AccessModules.Caixa] == 2 && d[AccessModules.Financeiro] == 1)), Times.Once);
            perfil.Permissions[AccessModules.Caixa].Should().Be(2);
            perfil.Permissions[AccessModules.Comissoes].Should().Be(0);
        }

        #endregion

        #region Acesso do usuário (cache)

        [Fact]
        public async Task GetUserAccessAsync_DuasChamadas_ConsultaOBancoUmaVez()
        {
            var id = Guid.NewGuid();
            _repo.Setup(r => r.GetUserAccessAsync(id)).ReturnsAsync(new UserAccess
            {
                UserId = id, Active = true, ProfileId = AccessProfiles.Vendedor, ProfileName = "Vendedor",
                Permissions = new() { [AccessModules.Vendas] = 2 }
            });

            var a = await _service.GetUserAccessAsync(id);
            var b = await _service.GetUserAccessAsync(id);

            a!.Nivel(AccessModules.Vendas).Should().Be(2);
            a.Permissions.Should().HaveCount(AccessModules.Todos.Length);
            b.Should().BeSameAs(a);
            _repo.Verify(r => r.GetUserAccessAsync(id), Times.Once);
        }

        [Fact]
        public async Task GetUserAccessAsync_DepoisDeInvalidar_ConsultaDeNovo()
        {
            var id = Guid.NewGuid();
            _repo.Setup(r => r.GetUserAccessAsync(id)).ReturnsAsync(new UserAccess { UserId = id, Active = true, ProfileId = AccessProfiles.Gerente });

            await _service.GetUserAccessAsync(id);
            _service.InvalidateUser(id);
            await _service.GetUserAccessAsync(id);
            _service.InvalidateAll();
            await _service.GetUserAccessAsync(id);

            _repo.Verify(r => r.GetUserAccessAsync(id), Times.Exactly(3));
        }

        [Fact]
        public async Task GetUserAccessAsync_Admin_TudoEmTodosOsModulos()
        {
            var id = Guid.NewGuid();
            _repo.Setup(r => r.GetUserAccessAsync(id)).ReturnsAsync(new UserAccess { UserId = id, Active = true, ProfileId = AccessProfiles.Admin });

            var acesso = await _service.GetUserAccessAsync(id);

            acesso!.Permissions.Values.Should().OnlyContain(n => n == AccessLevel.Tudo);
            acesso.IsAdmin.Should().BeTrue();
        }

        [Fact]
        public async Task GetUserAccessAsync_UsuarioInexistente_RetornaNull()
        {
            var id = Guid.NewGuid();
            _repo.Setup(r => r.GetUserAccessAsync(id)).ReturnsAsync((UserAccess?)null);

            (await _service.GetUserAccessAsync(id)).Should().BeNull();
        }

        #endregion

        #region Política de senha

        [Theory]
        [InlineData(null, "Informe a senha.")]
        [InlineData("abc12", "8 caracteres")]
        [InlineData("somenteletras", "letras e números")]
        [InlineData("12345678", "letras e números")]
        public void SenhaPolitica_SenhaFraca_RetornaMotivo(string? senha, string trecho)
        {
            SenhaPolitica.Validar(senha).Should().Contain(trecho);
        }

        [Fact]
        public void SenhaPolitica_SenhaForte_RetornaNull()
        {
            SenhaPolitica.Validar("loja2026ok").Should().BeNull();
        }

        [Fact]
        public void ChangePasswordValidator_NovaIgualAtual_Falha()
        {
            var r = new UserChangePasswordDtoValidator().Validate(new UserChangePasswordDto
            {
                UserId = Guid.NewGuid(), OldPassword = "loja2026ok", NewPassword = "loja2026ok", ConfirmPassword = "loja2026ok"
            });

            r.IsValid.Should().BeFalse();
            r.Errors.Should().Contain(e => e.ErrorMessage.Contains("diferente da atual"));
        }

        #endregion
    }
}
