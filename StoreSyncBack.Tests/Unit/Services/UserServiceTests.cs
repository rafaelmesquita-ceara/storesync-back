using FluentAssertions;
using Microsoft.Extensions.Options;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Services;
using StoreSyncBack.Tests.Fixtures;
using FluentValidation;
using FluentValidation.Results;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    public class UserServiceTests
    {
        private readonly Mock<IUserRepository> _userRepoMock;
        private readonly Mock<IEmployeeRepository> _employeeRepoMock;
        private readonly Mock<IRefreshTokenRepository> _refreshRepoMock;
        private readonly Mock<IValidator<UserLoginDto>> _loginValidatorMock;
        private readonly Mock<IValidator<UserChangePasswordDto>> _changePasswordValidatorMock;
        private readonly Mock<IAccessRepository> _accessRepoMock = new();
        private readonly Mock<IAccessCache> _accessCacheMock = new();
        private readonly UserService _userService;
        private readonly JwtSettings _jwtSettings;

        public UserServiceTests()
        {
            _userRepoMock = new Mock<IUserRepository>();
            _employeeRepoMock = new Mock<IEmployeeRepository>();
            _refreshRepoMock = new Mock<IRefreshTokenRepository>();
            _loginValidatorMock = new Mock<IValidator<UserLoginDto>>();
            _changePasswordValidatorMock = new Mock<IValidator<UserChangePasswordDto>>();

            _jwtSettings = new JwtSettings
            {
                Key = "esta-e-uma-chave-super-secreta-32-chars",
                Issuer = "StoreSyncBack",
                Audience = "StoreSyncBackClients",
                ExpiresMinutes = 60,
                RefreshTokenDays = 30
            };

            var jwtOptionsMock = new Mock<IOptions<JwtSettings>>();
            jwtOptionsMock.Setup(o => o.Value).Returns(_jwtSettings);

            _userService = new UserService(
                _userRepoMock.Object,
                _employeeRepoMock.Object,
                _refreshRepoMock.Object,
                jwtOptionsMock.Object,
                _loginValidatorMock.Object,
                _changePasswordValidatorMock.Object,
                _accessRepoMock.Object,
                _accessCacheMock.Object
            );

            // Etapa 7: perfis válidos, funcionário existente e sem outro usuário.
            _accessRepoMock.Setup(r => r.GetProfileAsync(It.IsAny<string>()))
                .ReturnsAsync((string id) => new AccessProfile { ProfileId = id, Name = id });
            _accessRepoMock.Setup(r => r.FindUserByEmployeeAsync(It.IsAny<Guid>(), It.IsAny<Guid?>())).ReturnsAsync(DuplicateCheck.None);
            _employeeRepoMock.Setup(r => r.GetEmployeeByIdAsync(It.IsAny<Guid>())).ReturnsAsync(TestData.CreateEmployee());
        }

        #region GetAllUsersAsync

        [Fact]
        public async Task GetAllUsersAsync_UsuariosExistem_RetornaListaDeUsuarios()
        {
            // Arrange
            var expectedUsers = TestData.CreateUsers(3);
            var paginated = new PaginatedResult<User> { Items = expectedUsers, TotalCount = 3 };
            _userRepoMock.Setup(r => r.GetAllUsersAsync(It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(paginated);

            // Act
            var result = await _userService.GetAllUsersAsync();

            // Assert
            result.Should().NotBeNull();
            result.Items.Should().HaveCount(3);
            _userRepoMock.Verify(r => r.GetAllUsersAsync(It.IsAny<int>(), It.IsAny<int>()), Times.Once);
        }

        #endregion

        #region GetUserByIdAsync

        [Fact]
        public async Task GetUserByIdAsync_UsuarioExistente_RetornaUsuario()
        {
            // Arrange
            var expectedUser = TestData.CreateUser("testuser");
            _userRepoMock.Setup(r => r.GetUserByIdAsync(expectedUser.UserId))
                .ReturnsAsync(expectedUser);

            // Act
            var result = await _userService.GetUserByIdAsync(expectedUser.UserId);

            // Assert
            result.Should().NotBeNull();
            result!.UserId.Should().Be(expectedUser.UserId);
            result.Login.Should().Be("testuser");
        }

        [Fact]
        public async Task GetUserByIdAsync_UsuarioInexistente_RetornaNull()
        {
            // Arrange
            var userId = Guid.NewGuid();
            _userRepoMock.Setup(r => r.GetUserByIdAsync(userId))
                .ReturnsAsync((User?)null);

            // Act
            var result = await _userService.GetUserByIdAsync(userId);

            // Assert
            result.Should().BeNull();
        }

        #endregion

        #region Login

        [Fact]
        public async Task Login_CredenciaisValidas_RetornaUsuarioComToken()
        {
            // Arrange
            var loginDto = TestData.CreateUserLoginDto("admin", "admin123");
            var user = TestData.CreateUser("admin");
            user.Password = BCrypt.Net.BCrypt.HashPassword("admin123");
            var employee = TestData.CreateEmployee("admin");

            _loginValidatorMock.Setup(v => v.ValidateAsync(It.IsAny<UserLoginDto>(), default))
                .ReturnsAsync(new ValidationResult());
            _userRepoMock.Setup(r => r.Login(It.IsAny<UserLoginDto>()))
                .ReturnsAsync(user);
            _employeeRepoMock.Setup(r => r.GetEmployeeByIdAsync(It.IsAny<Guid>()))
                .ReturnsAsync(employee);

            // Act
            var result = await _userService.Login(loginDto);

            // Assert
            result.Should().NotBeNull();
            result!.Login.Should().Be("admin");
            result.Token.Should().NotBeNullOrEmpty();
            result.Password.Should().BeNull();
        }

        [Fact]
        public async Task Login_DtoInvalido_LancaArgumentException()
        {
            // Arrange
            var loginDto = TestData.CreateUserLoginDto();
            var validationFailures = new List<ValidationFailure>
            {
                new("Login", "Login é obrigatório")
            };

            _loginValidatorMock.Setup(v => v.ValidateAsync(It.IsAny<UserLoginDto>(), default))
                .ReturnsAsync(new ValidationResult(validationFailures));

            // Act & Assert
            await Assert.ThrowsAsync<ArgumentException>(() => _userService.Login(loginDto));
        }

        [Fact]
        public async Task Login_UsuarioNaoEncontrado_RetornaNull()
        {
            // Arrange
            var loginDto = TestData.CreateUserLoginDto("naoexiste", "senha");

            _loginValidatorMock.Setup(v => v.ValidateAsync(It.IsAny<UserLoginDto>(), default))
                .ReturnsAsync(new ValidationResult());
            _userRepoMock.Setup(r => r.Login(It.IsAny<UserLoginDto>()))
                .ReturnsAsync((User?)null);

            // Act
            var result = await _userService.Login(loginDto);

            // Assert
            result.Should().BeNull();
        }

        [Fact]
        public async Task Login_SenhaIncorreta_RetornaNull()
        {
            // Arrange
            var loginDto = TestData.CreateUserLoginDto("admin", "senhaerrada");
            var user = TestData.CreateUser("admin");
            user.Password = BCrypt.Net.BCrypt.HashPassword("senhacerta");

            _loginValidatorMock.Setup(v => v.ValidateAsync(It.IsAny<UserLoginDto>(), default))
                .ReturnsAsync(new ValidationResult());
            _userRepoMock.Setup(r => r.Login(It.IsAny<UserLoginDto>()))
                .ReturnsAsync(user);

            // Act
            var result = await _userService.Login(loginDto);

            // Assert
            result.Should().BeNull();
        }

        [Fact]
        public async Task Login_SenhaNullNoUsuario_RetornaNull()
        {
            // Arrange
            var loginDto = TestData.CreateUserLoginDto("admin", "admin");
            var user = TestData.CreateUser("admin");
            user.Password = null;

            _loginValidatorMock.Setup(v => v.ValidateAsync(It.IsAny<UserLoginDto>(), default))
                .ReturnsAsync(new ValidationResult());
            _userRepoMock.Setup(r => r.Login(It.IsAny<UserLoginDto>()))
                .ReturnsAsync(user);

            // Act
            var result = await _userService.Login(loginDto);

            // Assert
            result.Should().BeNull();
        }

        #endregion

        #region CreateUserAsync

        [Fact]
        public async Task CreateUserAsync_UsuarioValido_RetornaIdCriado()
        {
            // Arrange
            var user = TestData.CreateUser("novousuario", "senha123");
            _userRepoMock.Setup(r => r.CreateUserAsync(It.IsAny<User>()))
                .ReturnsAsync(1);

            // Act
            var result = await _userService.CreateUserAsync(user);

            // Assert
            result.Should().Be(1);
            _userRepoMock.Verify(r => r.CreateUserAsync(It.Is<User>(
                u => u.Login == "novousuario")), Times.Once);
        }

        [Fact]
        public async Task CreateUserAsync_UsuarioNull_LancaArgumentNullException()
        {
            // Arrange
            User? user = null;

            // Act & Assert
            await Assert.ThrowsAsync<ArgumentNullException>(() =>
                _userService.CreateUserAsync(user!));
        }

        [Fact]
        public async Task CreateUserAsync_LoginVazio_LancaArgumentException()
        {
            // Arrange
            var user = TestData.CreateUser("", "senha123");

            // Act & Assert
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _userService.CreateUserAsync(user));
        }

        [Fact]
        public async Task CreateUserAsync_SenhaVazia_LancaArgumentException()
        {
            // Arrange
            var user = TestData.CreateUser("usuario", "");

            // Act & Assert
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _userService.CreateUserAsync(user));
        }

        [Fact]
        public async Task CreateUserAsync_SenhaEhHasheada()
        {
            // Arrange
            var plainPassword = "senha123";
            var user = TestData.CreateUser("usuario", plainPassword);
            string? capturedPassword = null;

            _userRepoMock.Setup(r => r.CreateUserAsync(It.IsAny<User>()))
                .Callback<User>(u => capturedPassword = u.Password)
                .ReturnsAsync(1);

            // Act
            await _userService.CreateUserAsync(user);

            // Assert
            capturedPassword.Should().NotBeNullOrEmpty();
            capturedPassword.Should().NotBe(plainPassword);
            BCrypt.Net.BCrypt.Verify(plainPassword, capturedPassword).Should().BeTrue();
        }

        #endregion

        #region UpdateUserAsync

        [Fact]
        public async Task UpdateUserAsync_UsuarioValido_RetornaLinhasAfetadas()
        {
            // Arrange
            var userId = Guid.NewGuid();
            var user = TestData.CreateUser("usuario");
            user.UserId = userId;
            var existing = TestData.CreateUser("usuario");
            existing.UserId = userId;
            existing.Password = "hash-existente";
            existing.EmployeeId = Guid.NewGuid();

            _userRepoMock.Setup(r => r.GetUserByIdAsync(userId))
                .ReturnsAsync(existing);
            _userRepoMock.Setup(r => r.UpdateUserAsync(It.IsAny<User>()))
                .ReturnsAsync(1);

            // Act
            var result = await _userService.UpdateUserAsync(user);

            // Assert
            result.Should().Be(1);
        }

        [Fact]
        public async Task UpdateUserAsync_UsuarioNull_LancaArgumentNullException()
        {
            // Arrange
            User? user = null;

            // Act & Assert
            await Assert.ThrowsAsync<ArgumentNullException>(() =>
                _userService.UpdateUserAsync(user!));
        }

        [Fact]
        public async Task UpdateUserAsync_UserIdVazio_LancaArgumentException()
        {
            // Arrange
            var user = TestData.CreateUser("usuario");
            user.UserId = Guid.Empty;

            // Act & Assert
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _userService.UpdateUserAsync(user));
        }

        [Fact]
        public async Task UpdateUserAsync_ComSenha_SenhaEhHasheada()
        {
            // Arrange
            var plainPassword = "novasenha1";
            var userId = Guid.NewGuid();
            var user = TestData.CreateUser("usuario", plainPassword);
            user.UserId = userId;
            var existing = TestData.CreateUser("usuario", BCrypt.Net.BCrypt.HashPassword("antiga"));
            existing.UserId = userId;
            existing.EmployeeId = Guid.NewGuid();
            string? capturedPassword = null;

            _userRepoMock.Setup(r => r.GetUserByIdAsync(userId))
                .ReturnsAsync(existing);
            _userRepoMock.Setup(r => r.UpdateUserAsync(It.IsAny<User>()))
                .Callback<User>(u => capturedPassword = u.Password)
                .ReturnsAsync(1);

            // Act
            await _userService.UpdateUserAsync(user);

            // Assert
            capturedPassword.Should().NotBe(plainPassword);
            BCrypt.Net.BCrypt.Verify(plainPassword, capturedPassword!).Should().BeTrue();
        }

        [Fact]
        public async Task UpdateUserAsync_SemSenha_NaoAlteraSenha()
        {
            // Arrange
            var userId = Guid.NewGuid();
            const string preservedHash = "hash-armazenado";
            var user = TestData.CreateUser("usuario");
            user.UserId = userId;
            user.Password = null;

            var existing = TestData.CreateUser("usuario");
            existing.UserId = userId;
            existing.Password = preservedHash;
            existing.EmployeeId = Guid.NewGuid();

            _userRepoMock.Setup(r => r.GetUserByIdAsync(userId))
                .ReturnsAsync(existing);
            _userRepoMock.Setup(r => r.UpdateUserAsync(It.IsAny<User>()))
                .ReturnsAsync(1);

            // Act
            await _userService.UpdateUserAsync(user);

            // Assert
            _userRepoMock.Verify(r => r.UpdateUserAsync(It.Is<User>(
                u => u.Password == preservedHash)), Times.Once);
        }

        [Fact]
        public async Task UpdateUserAsync_UsuarioInexistente_LancaArgumentException()
        {
            var user = TestData.CreateUser("usuario");
            user.UserId = Guid.NewGuid();

            _userRepoMock.Setup(r => r.GetUserByIdAsync(user.UserId))
                .ReturnsAsync((User?)null);

            await Assert.ThrowsAsync<ArgumentException>(() =>
                _userService.UpdateUserAsync(user));
        }

        #endregion

        #region DeleteUserAsync

        [Fact]
        public async Task DeleteUserAsync_IdValido_RetornaLinhasAfetadas()
        {
            // Arrange
            var userId = Guid.NewGuid();
            _userRepoMock.Setup(r => r.DeleteUserAsync(userId))
                .ReturnsAsync(1);

            // Act
            var result = await _userService.DeleteUserAsync(userId);

            // Assert
            result.Should().Be(1);
        }

        [Fact]
        public async Task DeleteUserAsync_IdVazio_LancaArgumentException()
        {
            // Arrange
            var userId = Guid.Empty;

            // Act & Assert
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _userService.DeleteUserAsync(userId));
        }

        #endregion

        #region ChangeUserPasswordAsync

        [Fact]
        public async Task ChangeUserPasswordAsync_DadosValidos_RetornaTrue()
        {
            // Arrange
            var userId = Guid.NewGuid();
            var dto = TestData.CreateUserChangePasswordDto(userId, "senhaantiga", "novasenha1");
            var user = TestData.CreateUser("usuario", BCrypt.Net.BCrypt.HashPassword("senhaantiga"));
            user.UserId = userId;

            _changePasswordValidatorMock.Setup(v => v.ValidateAsync(It.IsAny<UserChangePasswordDto>(), default))
                .ReturnsAsync(new ValidationResult());
            _userRepoMock.Setup(r => r.GetUserByIdAsync(userId))
                .ReturnsAsync(user);
            _userRepoMock.Setup(r => r.UpdateUserAsync(It.IsAny<User>()))
                .ReturnsAsync(1);

            // Act
            var result = await _userService.ChangeUserPasswordAsync(dto);

            // Assert
            result.Should().BeTrue();
        }

        [Fact]
        public async Task ChangeUserPasswordAsync_DtoInvalido_LancaArgumentException()
        {
            // Arrange
            var dto = TestData.CreateUserChangePasswordDto(Guid.NewGuid());
            var validationFailures = new List<ValidationFailure>
            {
                new("OldPassword", "Senha antiga é obrigatória")
            };

            _changePasswordValidatorMock.Setup(v => v.ValidateAsync(It.IsAny<UserChangePasswordDto>(), default))
                .ReturnsAsync(new ValidationResult(validationFailures));

            // Act & Assert
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _userService.ChangeUserPasswordAsync(dto));
        }

        [Fact]
        public async Task ChangeUserPasswordAsync_UsuarioNaoEncontrado_LancaArgumentException()
        {
            // Arrange
            var userId = Guid.NewGuid();
            var dto = TestData.CreateUserChangePasswordDto(userId);

            _changePasswordValidatorMock.Setup(v => v.ValidateAsync(It.IsAny<UserChangePasswordDto>(), default))
                .ReturnsAsync(new ValidationResult());
            _userRepoMock.Setup(r => r.GetUserByIdAsync(userId))
                .ReturnsAsync((User?)null);

            // Act & Assert
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _userService.ChangeUserPasswordAsync(dto));
        }

        [Fact]
        public async Task ChangeUserPasswordAsync_SenhaAntigaIncorreta_LancaArgumentException()
        {
            // Arrange
            var userId = Guid.NewGuid();
            var dto = TestData.CreateUserChangePasswordDto(userId, "senhaerrada", "novasenha1");
            var user = TestData.CreateUser("usuario", BCrypt.Net.BCrypt.HashPassword("senhacerta"));
            user.UserId = userId;

            _changePasswordValidatorMock.Setup(v => v.ValidateAsync(It.IsAny<UserChangePasswordDto>(), default))
                .ReturnsAsync(new ValidationResult());
            _userRepoMock.Setup(r => r.GetUserByIdAsync(userId))
                .ReturnsAsync(user);

            // Act & Assert
            var exception = await Assert.ThrowsAsync<ArgumentException>(() =>
                _userService.ChangeUserPasswordAsync(dto));
            exception.Message.Should().Contain("Senha antiga inválida");
        }

        [Fact]
        public async Task ChangeUserPasswordAsync_SenhaAntigaNullNoUsuario_LancaArgumentException()
        {
            // Arrange
            var userId = Guid.NewGuid();
            var dto = TestData.CreateUserChangePasswordDto(userId, "qualquer", "novasenha1");
            var user = TestData.CreateUser("usuario");
            user.UserId = userId;
            user.Password = null;

            _changePasswordValidatorMock.Setup(v => v.ValidateAsync(It.IsAny<UserChangePasswordDto>(), default))
                .ReturnsAsync(new ValidationResult());
            _userRepoMock.Setup(r => r.GetUserByIdAsync(userId))
                .ReturnsAsync(user);

            // Act & Assert
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _userService.ChangeUserPasswordAsync(dto));
        }

        #endregion

        #region Sessão (papel no token e refresh token)

        private User ArrangeLoginValido(string role = "admin")
        {
            var user = TestData.CreateUser("admin");
            user.Password = BCrypt.Net.BCrypt.HashPassword("admin123");
            var employee = TestData.CreateEmployee(role);
            employee.EmployeeId = user.EmployeeId!.Value;

            _loginValidatorMock.Setup(v => v.ValidateAsync(It.IsAny<UserLoginDto>(), default))
                .ReturnsAsync(new ValidationResult());
            _userRepoMock.Setup(r => r.Login(It.IsAny<UserLoginDto>())).ReturnsAsync(user);
            _employeeRepoMock.Setup(r => r.GetEmployeeByIdAsync(user.EmployeeId!.Value)).ReturnsAsync(employee);
            return user;
        }

        private static string Sha256(string value) =>
            Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(value)));

        private static string RoleDoToken(string jwt) =>
            new System.IdentityModel.Tokens.Jwt.JwtSecurityTokenHandler().ReadJwtToken(jwt)
                .Claims.First(c => c.Type == System.Security.Claims.ClaimTypes.Role || c.Type == "role").Value;

        [Fact]
        public async Task Login_CredenciaisValidas_TokenContemPerfilDoUsuario()
        {
            // Etapa 7: o perfil vem do usuário, não mais do papel do funcionário.
            var user = ArrangeLoginValido(role: "vendedor");
            user.ProfileId = AccessProfiles.Admin;

            var result = await _userService.Login(TestData.CreateUserLoginDto("admin", "admin123"));

            RoleDoToken(result!.Token!).Should().Be("admin");
        }

        [Fact]
        public async Task Login_CredenciaisValidas_EmiteRefreshTokenEGuardaSoOHash()
        {
            var user = ArrangeLoginValido();
            RefreshToken? salvo = null;
            _refreshRepoMock.Setup(r => r.CreateAsync(It.IsAny<RefreshToken>()))
                .Callback<RefreshToken>(t => salvo = t)
                .Returns(Task.CompletedTask);

            var result = await _userService.Login(TestData.CreateUserLoginDto("admin", "admin123"));

            result!.RefreshToken.Should().NotBeNullOrWhiteSpace();
            salvo.Should().NotBeNull();
            salvo!.UserId.Should().Be(user.UserId);
            salvo.TokenHash.Should().Be(Sha256(result.RefreshToken!));
            salvo.TokenHash.Should().NotBe(result.RefreshToken);
            salvo.ExpiresAt.Should().BeCloseTo(DateTime.UtcNow.AddDays(_jwtSettings.RefreshTokenDays), TimeSpan.FromMinutes(1));
            result.RefreshTokenExpiresAt.Should().Be(salvo.ExpiresAt);
        }

        [Fact]
        public async Task RefreshAsync_TokenValido_RotacionaERetornaNovoPar()
        {
            var user = TestData.CreateUser("vendedor1");
            user.ProfileId = AccessProfiles.Vendedor;
            var employee = TestData.CreateEmployee("vendedor");
            var atual = new RefreshToken
            {
                RefreshTokenId = Guid.NewGuid(),
                UserId = user.UserId,
                TokenHash = Sha256("token-atual"),
                ExpiresAt = DateTime.UtcNow.AddDays(5)
            };
            RefreshToken? novo = null;

            _refreshRepoMock.Setup(r => r.GetByHashAsync(Sha256("token-atual"))).ReturnsAsync(atual);
            _refreshRepoMock.Setup(r => r.CreateAsync(It.IsAny<RefreshToken>()))
                .Callback<RefreshToken>(t => novo = t)
                .Returns(Task.CompletedTask);
            _userRepoMock.Setup(r => r.GetUserByIdAsync(user.UserId)).ReturnsAsync(user);
            _employeeRepoMock.Setup(r => r.GetEmployeeByIdAsync(user.EmployeeId!.Value)).ReturnsAsync(employee);

            var result = await _userService.RefreshAsync("token-atual");

            result.Should().NotBeNull();
            result!.Token.Should().NotBeNullOrEmpty();
            RoleDoToken(result.Token!).Should().Be("vendedor");
            result.Password.Should().BeNull();
            result.RefreshToken.Should().NotBe("token-atual");
            novo!.TokenHash.Should().Be(Sha256(result.RefreshToken!));
            _refreshRepoMock.Verify(r => r.RevokeAsync(atual.RefreshTokenId, novo.RefreshTokenId), Times.Once);
        }

        [Fact]
        public async Task RefreshAsync_TokenDesconhecido_RetornaNull()
        {
            _refreshRepoMock.Setup(r => r.GetByHashAsync(It.IsAny<string>())).ReturnsAsync((RefreshToken?)null);

            var result = await _userService.RefreshAsync("qualquer");

            result.Should().BeNull();
            _refreshRepoMock.Verify(r => r.CreateAsync(It.IsAny<RefreshToken>()), Times.Never);
        }

        [Fact]
        public async Task RefreshAsync_TokenExpirado_RetornaNull()
        {
            var expirado = new RefreshToken
            {
                RefreshTokenId = Guid.NewGuid(),
                UserId = Guid.NewGuid(),
                TokenHash = Sha256("velho"),
                ExpiresAt = DateTime.UtcNow.AddMinutes(-1)
            };
            _refreshRepoMock.Setup(r => r.GetByHashAsync(Sha256("velho"))).ReturnsAsync(expirado);

            var result = await _userService.RefreshAsync("velho");

            result.Should().BeNull();
            _refreshRepoMock.Verify(r => r.CreateAsync(It.IsAny<RefreshToken>()), Times.Never);
        }

        [Fact]
        public async Task RefreshAsync_TokenJaRevogado_RevogaTodasAsSessoesDoUsuario()
        {
            // reutilização de um token já trocado indica vazamento: derruba todas as sessões
            var revogado = new RefreshToken
            {
                RefreshTokenId = Guid.NewGuid(),
                UserId = Guid.NewGuid(),
                TokenHash = Sha256("reusado"),
                ExpiresAt = DateTime.UtcNow.AddDays(5),
                RevokedAt = DateTime.UtcNow.AddMinutes(-10)
            };
            _refreshRepoMock.Setup(r => r.GetByHashAsync(Sha256("reusado"))).ReturnsAsync(revogado);

            var result = await _userService.RefreshAsync("reusado");

            result.Should().BeNull();
            _refreshRepoMock.Verify(r => r.RevokeAllForUserAsync(revogado.UserId), Times.Once);
        }

        [Fact]
        public async Task RefreshAsync_UsuarioExcluido_RetornaNull()
        {
            var token = new RefreshToken
            {
                RefreshTokenId = Guid.NewGuid(),
                UserId = Guid.NewGuid(),
                TokenHash = Sha256("orfao"),
                ExpiresAt = DateTime.UtcNow.AddDays(5)
            };
            _refreshRepoMock.Setup(r => r.GetByHashAsync(Sha256("orfao"))).ReturnsAsync(token);
            _userRepoMock.Setup(r => r.GetUserByIdAsync(token.UserId)).ReturnsAsync((User?)null);

            var result = await _userService.RefreshAsync("orfao");

            result.Should().BeNull();
        }

        [Fact]
        public async Task LogoutAsync_TokenExistente_RevogaToken()
        {
            var token = new RefreshToken
            {
                RefreshTokenId = Guid.NewGuid(),
                UserId = Guid.NewGuid(),
                TokenHash = Sha256("sair"),
                ExpiresAt = DateTime.UtcNow.AddDays(5)
            };
            _refreshRepoMock.Setup(r => r.GetByHashAsync(Sha256("sair"))).ReturnsAsync(token);

            await _userService.LogoutAsync("sair");

            _refreshRepoMock.Verify(r => r.RevokeAsync(token.RefreshTokenId, null), Times.Once);
        }

        #endregion
    }
}
