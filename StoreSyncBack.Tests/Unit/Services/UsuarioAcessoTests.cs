using FluentAssertions;
using FluentValidation;
using FluentValidation.Results;
using Microsoft.Extensions.Options;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;
using StoreSyncBack.Services;
using StoreSyncBack.Tests.Fixtures;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    /// <summary>Etapa 7: perfil no usuário, ativo/inativo, usuário sem funcionário, política de senha.</summary>
    public class UsuarioAcessoTests
    {
        private readonly Mock<IUserRepository> _repo = new();
        private readonly Mock<IEmployeeRepository> _employees = new();
        private readonly Mock<IRefreshTokenRepository> _refresh = new();
        private readonly Mock<IAccessRepository> _access = new();
        private readonly Mock<IAccessCache> _cache = new();
        private readonly Mock<IValidator<UserLoginDto>> _loginValidator = new();
        private readonly Mock<IValidator<UserChangePasswordDto>> _changeValidator = new();
        private readonly UserService _service;

        public UsuarioAcessoTests()
        {
            var jwt = Options.Create(new JwtSettings
            {
                Key = "esta-e-uma-chave-super-secreta-32-chars", Issuer = "StoreSyncBack", Audience = "StoreSyncBackClients"
            });
            _loginValidator.Setup(v => v.ValidateAsync(It.IsAny<UserLoginDto>(), default)).ReturnsAsync(new ValidationResult());
            _changeValidator.Setup(v => v.ValidateAsync(It.IsAny<UserChangePasswordDto>(), default)).ReturnsAsync(new ValidationResult());
            _access.Setup(r => r.GetProfileAsync(It.IsAny<string>()))
                .ReturnsAsync((string id) => id is AccessProfiles.Admin or AccessProfiles.Gerente or AccessProfiles.Vendedor
                    ? new AccessProfile { ProfileId = id, Name = id } : null);
            _access.Setup(r => r.FindUserByEmployeeAsync(It.IsAny<Guid>(), It.IsAny<Guid?>())).ReturnsAsync(DuplicateCheck.None);
            _repo.Setup(r => r.FindDuplicateLoginAsync(It.IsAny<string>(), It.IsAny<Guid?>())).ReturnsAsync(DuplicateCheck.None);
            _repo.Setup(r => r.CreateUserAsync(It.IsAny<User>())).ReturnsAsync(1);
            _repo.Setup(r => r.UpdateUserAsync(It.IsAny<User>())).ReturnsAsync(1);
            _repo.Setup(r => r.DeleteUserAsync(It.IsAny<Guid>())).ReturnsAsync(1);

            _service = new UserService(_repo.Object, _employees.Object, _refresh.Object, jwt,
                _loginValidator.Object, _changeValidator.Object, _access.Object, _cache.Object);
        }

        private User Existente(string perfil = AccessProfiles.Vendedor, bool ativo = true, string senha = "loja2026ok")
        {
            var u = TestData.CreateUser("julia.martins", BCrypt.Net.BCrypt.HashPassword(senha));
            u.ProfileId = perfil;
            u.Active = ativo;
            _repo.Setup(r => r.GetUserByIdAsync(u.UserId)).ReturnsAsync(u);
            _repo.Setup(r => r.Login(It.IsAny<UserLoginDto>())).ReturnsAsync(u);
            return u;
        }

        private static string PerfilDoToken(string jwt) =>
            new System.IdentityModel.Tokens.Jwt.JwtSecurityTokenHandler().ReadJwtToken(jwt)
                .Claims.First(c => c.Type == System.Security.Claims.ClaimTypes.Role || c.Type == "role").Value;

        #region Login

        [Fact]
        public async Task Login_UsuarioInativo_LancaUserInactive403()
        {
            Existente(ativo: false);

            var ex = await Assert.ThrowsAsync<BusinessException>(() =>
                _service.Login(new UserLoginDto { Login = "julia.martins", Password = "loja2026ok" }));

            ex.Code.Should().Be("user_inactive");
            ex.Status.Should().Be(403);
            _refresh.Verify(r => r.CreateAsync(It.IsAny<RefreshToken>()), Times.Never);
        }

        [Fact]
        public async Task Login_InativoComSenhaErrada_RetornaNullSemRevelarSituacao()
        {
            Existente(ativo: false);

            var result = await _service.Login(new UserLoginDto { Login = "julia.martins", Password = "errada123" });

            result.Should().BeNull();
        }

        [Fact]
        public async Task Login_UsuarioSemFuncionario_EntraComPerfilNoToken()
        {
            var u = Existente(perfil: AccessProfiles.Gerente);
            u.EmployeeId = null;

            var result = await _service.Login(new UserLoginDto { Login = "julia.martins", Password = "loja2026ok" });

            result!.Employee.Should().BeNull();
            PerfilDoToken(result.Token!).Should().Be(AccessProfiles.Gerente);
            _employees.Verify(r => r.GetEmployeeByIdAsync(It.IsAny<Guid>()), Times.Never);
        }

        [Fact]
        public async Task RefreshAsync_UsuarioInativo_RetornaNullERevogaSessoes()
        {
            var u = Existente(ativo: false);
            _refresh.Setup(r => r.GetByHashAsync(It.IsAny<string>())).ReturnsAsync(new RefreshToken
            {
                RefreshTokenId = Guid.NewGuid(), UserId = u.UserId, ExpiresAt = DateTime.UtcNow.AddDays(1)
            });

            var result = await _service.RefreshAsync("qualquer");

            result.Should().BeNull();
            _refresh.Verify(r => r.RevokeAllForUserAsync(u.UserId), Times.Once);
        }

        #endregion

        #region Criação

        [Fact]
        public async Task CreateUserAsync_SenhaFraca_LancaArgumentExceptionNoCampoPassword()
        {
            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.CreateUserAsync(new User { Login = "pedro", Password = "123456" }));

            ex.ParamName.Should().Be("password");
            ex.Message.Should().Contain("8 caracteres");
        }

        [Fact]
        public async Task CreateUserAsync_SemPerfilESemAtivo_CriaGerenteAtivoSemFuncionario()
        {
            await _service.CreateUserAsync(new User { Login = "contador", Password = "contas2026" });

            _repo.Verify(r => r.CreateUserAsync(It.Is<User>(u =>
                u.ProfileId == AccessProfiles.Gerente && u.Active == true && u.EmployeeId == null)), Times.Once);
        }

        [Fact]
        public async Task CreateUserAsync_PerfilInexistente_LancaArgumentExceptionNoCampoProfileId()
        {
            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.CreateUserAsync(new User { Login = "pedro", Password = "loja2026ok", ProfileId = "caixa" }));

            ex.ParamName.Should().Be("profileId");
        }

        [Fact]
        public async Task CreateUserAsync_FuncionarioInexistente_LancaArgumentExceptionNoCampoEmployeeId()
        {
            var emp = Guid.NewGuid();
            _employees.Setup(r => r.GetEmployeeByIdAsync(emp)).ReturnsAsync((Employee?)null);

            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.CreateUserAsync(new User { Login = "pedro", Password = "loja2026ok", EmployeeId = emp }));

            ex.ParamName.Should().Be("employeeId");
        }

        [Fact]
        public async Task CreateUserAsync_FuncionarioJaTemUsuario_LancaEmployeeHasUser()
        {
            var emp = TestData.CreateEmployee();
            var outro = Guid.NewGuid();
            _employees.Setup(r => r.GetEmployeeByIdAsync(emp.EmployeeId)).ReturnsAsync(emp);
            _access.Setup(r => r.FindUserByEmployeeAsync(emp.EmployeeId, It.IsAny<Guid?>()))
                .ReturnsAsync(new DuplicateCheck { Exists = true, Id = outro, Name = "julia.martins" });

            var ex = await Assert.ThrowsAsync<BusinessException>(() =>
                _service.CreateUserAsync(new User { Login = "pedro", Password = "loja2026ok", EmployeeId = emp.EmployeeId }));

            ex.Code.Should().Be("employee_has_user");
            ex.Field.Should().Be("employeeId");
            ex.Extensions["userId"].Should().Be(outro);
            ex.Extensions["userLogin"].Should().Be("julia.martins");
        }

        #endregion

        #region Edição

        [Fact]
        public async Task UpdateUserAsync_SemPerfilESemAtivo_MantemOsAtuais()
        {
            // O desktop não conhece esses campos: manda null e nada muda.
            var u = Existente(perfil: AccessProfiles.Vendedor);
            var dto = new User { UserId = u.UserId, Login = u.Login, EmployeeId = u.EmployeeId };
            _employees.Setup(r => r.GetEmployeeByIdAsync(u.EmployeeId!.Value)).ReturnsAsync(TestData.CreateEmployee());

            await _service.UpdateUserAsync(dto);

            _repo.Verify(r => r.UpdateUserAsync(It.Is<User>(x => x.ProfileId == AccessProfiles.Vendedor && x.Active == true)), Times.Once);
            _cache.Verify(c => c.InvalidateUser(u.UserId), Times.Once);
        }

        [Fact]
        public async Task UpdateUserAsync_SemFuncionario_DesvinculaFuncionario()
        {
            var u = Existente();

            await _service.UpdateUserAsync(new User { UserId = u.UserId, Login = u.Login, EmployeeId = null });

            _repo.Verify(r => r.UpdateUserAsync(It.Is<User>(x => x.EmployeeId == null)), Times.Once);
        }

        [Fact]
        public async Task UpdateUserAsync_Desativar_RevogaSessoes()
        {
            var u = Existente();

            await _service.UpdateUserAsync(new User { UserId = u.UserId, Login = u.Login, Active = false });

            _repo.Verify(r => r.UpdateUserAsync(It.Is<User>(x => x.Active == false)), Times.Once);
            _refresh.Verify(r => r.RevokeAllForUserAsync(u.UserId), Times.Once);
        }

        [Fact]
        public async Task UpdateUserAsync_RebaixarUltimoAdmin_LancaLastAdmin()
        {
            var u = Existente(perfil: AccessProfiles.Admin);
            _access.Setup(r => r.CountOtherActiveAdminsAsync(u.UserId)).ReturnsAsync(0);

            var ex = await Assert.ThrowsAsync<BusinessException>(() =>
                _service.UpdateUserAsync(new User { UserId = u.UserId, Login = u.Login, ProfileId = AccessProfiles.Gerente }));

            ex.Code.Should().Be("last_admin");
            _repo.Verify(r => r.UpdateUserAsync(It.IsAny<User>()), Times.Never);
        }

        [Fact]
        public async Task UpdateUserAsync_DesativarUltimoAdmin_LancaLastAdmin()
        {
            var u = Existente(perfil: AccessProfiles.Admin);
            _access.Setup(r => r.CountOtherActiveAdminsAsync(u.UserId)).ReturnsAsync(0);

            var ex = await Assert.ThrowsAsync<BusinessException>(() =>
                _service.UpdateUserAsync(new User { UserId = u.UserId, Login = u.Login, Active = false }));

            ex.Code.Should().Be("last_admin");
        }

        [Fact]
        public async Task UpdateUserAsync_RebaixarAdminComOutroAdmin_Permite()
        {
            var u = Existente(perfil: AccessProfiles.Admin);
            _access.Setup(r => r.CountOtherActiveAdminsAsync(u.UserId)).ReturnsAsync(1);

            await _service.UpdateUserAsync(new User { UserId = u.UserId, Login = u.Login, ProfileId = AccessProfiles.Gerente });

            _repo.Verify(r => r.UpdateUserAsync(It.Is<User>(x => x.ProfileId == AccessProfiles.Gerente)), Times.Once);
        }

        [Fact]
        public async Task UpdateUserAsync_SenhaFraca_LancaArgumentExceptionNoCampoPassword()
        {
            var u = Existente();

            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.UpdateUserAsync(new User { UserId = u.UserId, Login = u.Login, Password = "abc" }));

            ex.ParamName.Should().Be("password");
        }

        [Fact]
        public async Task DeleteUserAsync_UltimoAdmin_LancaLastAdmin()
        {
            var u = Existente(perfil: AccessProfiles.Admin);
            _access.Setup(r => r.CountOtherActiveAdminsAsync(u.UserId)).ReturnsAsync(0);

            var ex = await Assert.ThrowsAsync<BusinessException>(() => _service.DeleteUserAsync(u.UserId));

            ex.Code.Should().Be("last_admin");
            _repo.Verify(r => r.DeleteUserAsync(It.IsAny<Guid>()), Times.Never);
        }

        [Fact]
        public async Task DeleteUserAsync_Vendedor_ExcluiEInvalidaCache()
        {
            var u = Existente();

            await _service.DeleteUserAsync(u.UserId);

            _repo.Verify(r => r.DeleteUserAsync(u.UserId), Times.Once);
            _cache.Verify(c => c.InvalidateUser(u.UserId), Times.Once);
        }

        #endregion

        #region Senha

        [Fact]
        public async Task ResetPasswordAsync_Valida_GravaHashERevogaSessoes()
        {
            var u = Existente();
            string? gravada = null;
            _repo.Setup(r => r.UpdateUserAsync(It.IsAny<User>())).Callback<User>(x => gravada = x.Password).ReturnsAsync(1);

            await _service.ResetPasswordAsync(u.UserId, "nova2026senha");

            BCrypt.Net.BCrypt.Verify("nova2026senha", gravada).Should().BeTrue();
            _refresh.Verify(r => r.RevokeAllForUserAsync(u.UserId), Times.Once);
        }

        [Fact]
        public async Task ResetPasswordAsync_SenhaFraca_LancaArgumentExceptionNoCampoNewPassword()
        {
            var u = Existente();

            var ex = await Assert.ThrowsAsync<ArgumentException>(() => _service.ResetPasswordAsync(u.UserId, "fraca"));

            ex.ParamName.Should().Be("newPassword");
        }

        [Fact]
        public async Task ResetPasswordAsync_UsuarioInexistente_LancaKeyNotFound()
        {
            var id = Guid.NewGuid();
            _repo.Setup(r => r.GetUserByIdAsync(id)).ReturnsAsync((User?)null);

            await Assert.ThrowsAsync<KeyNotFoundException>(() => _service.ResetPasswordAsync(id, "nova2026senha"));
        }

        [Fact]
        public async Task ChangeUserPasswordAsync_NovaIgualAtual_LancaArgumentExceptionNoCampoNewPassword()
        {
            var u = Existente(senha: "loja2026ok");

            var ex = await Assert.ThrowsAsync<ArgumentException>(() => _service.ChangeUserPasswordAsync(new UserChangePasswordDto
            {
                UserId = u.UserId, OldPassword = "loja2026ok", NewPassword = "loja2026ok", ConfirmPassword = "loja2026ok"
            }));

            ex.ParamName.Should().Be("newPassword");
        }

        [Fact]
        public async Task ChangeUserPasswordAsync_SenhaAtualErrada_LancaArgumentExceptionNoCampoOldPassword()
        {
            var u = Existente(senha: "loja2026ok");

            var ex = await Assert.ThrowsAsync<ArgumentException>(() => _service.ChangeUserPasswordAsync(new UserChangePasswordDto
            {
                UserId = u.UserId, OldPassword = "errada2026", NewPassword = "nova2026senha", ConfirmPassword = "nova2026senha"
            }));

            ex.ParamName.Should().Be("oldPassword");
        }

        [Fact]
        public async Task ChangeUserPasswordAsync_ValidadorFalha_UsaCampoDoErro()
        {
            _changeValidator.Setup(v => v.ValidateAsync(It.IsAny<UserChangePasswordDto>(), default))
                .ReturnsAsync(new ValidationResult(new[] { new ValidationFailure("ConfirmPassword", "As senhas devem ser iguais.") }));

            var ex = await Assert.ThrowsAsync<ArgumentException>(() =>
                _service.ChangeUserPasswordAsync(new UserChangePasswordDto { UserId = Guid.NewGuid() }));

            ex.ParamName.Should().Be("confirmPassword");
            ex.Message.Should().StartWith("As senhas devem ser iguais.");
        }

        #endregion
    }
}
