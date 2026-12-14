using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.Tokens;
using SharedModels;
using SharedModels.Interfaces;
using FluentValidation;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    public class JwtSettings
    {
        public string Key { get; set; } = "";
        public string Issuer { get; set; } = "";
        public string Audience { get; set; } = "";
        public int ExpiresMinutes { get; set; } = 60;
        public int RefreshTokenDays { get; set; } = 30;
    }

    public class UserService : IUserService, IUserSessionService, IUserQueryService, IUserAdminService
    {
        private readonly IUserRepository _repo;
        private readonly IEmployeeRepository _employeeRepo;
        private readonly IRefreshTokenRepository _refreshRepo;
        private readonly JwtSettings _jwtSettings;
        private readonly IValidator<UserLoginDto> _loginValidator;
        private readonly IValidator<UserChangePasswordDto> _changePasswordValidator;
        private readonly IAccessRepository _accessRepo;
        private readonly IAccessCache _accessCache;

        public UserService(
            IUserRepository repo,
            IEmployeeRepository employeeRepo,
            IRefreshTokenRepository refreshRepo,
            IOptions<JwtSettings> jwtOptions,
            IValidator<UserLoginDto> loginValidator,
            IValidator<UserChangePasswordDto> changePasswordValidator,
            IAccessRepository accessRepo,
            IAccessCache accessCache)
        {
            _repo = repo;
            _employeeRepo = employeeRepo;
            _refreshRepo = refreshRepo;
            _jwtSettings = jwtOptions.Value;
            _loginValidator = loginValidator;
            _changePasswordValidator = changePasswordValidator;
            _accessRepo = accessRepo;
            _accessCache = accessCache;
        }

        public Task<PaginatedResult<User>> GetAllUsersAsync(int limit = 50, int offset = 0) => _repo.GetAllUsersAsync(limit, offset);

        public Task<PaginatedResult<User>> SearchUsersAsync(UserFilter filter, int limit = 50, int offset = 0)
        {
            filter.Search = FiltroValidacao.Busca(filter.Search);
            filter.Profile = FiltroValidacao.Opcao(filter.Profile,
                new[] { AccessProfiles.Admin, AccessProfiles.Gerente, AccessProfiles.Vendedor }, "profile");
            return _repo.SearchUsersAsync(filter, limit, offset);
        }

        public Task<User?> GetUserByIdAsync(Guid userId) => _repo.GetUserByIdAsync(userId);

        public async Task<User?> Login(UserLoginDto userLoginDto)
        {
            var validation = await _loginValidator.ValidateAsync(userLoginDto);
            if (!validation.IsValid)
                throw new ArgumentException(string.Join("; ", validation.Errors.Select(e => e.ErrorMessage)));

            var user = await _repo.Login(userLoginDto);
            if (user == null)
                return null;

            // Verifica senha
            if (string.IsNullOrEmpty(user.Password) || !BCrypt.Net.BCrypt.Verify(userLoginDto.Password ?? "", user.Password))
                return null;

            // Só depois da senha conferida, para não revelar a situação de quem não sabe a senha.
            if (user.Active == false)
                throw new BusinessException("user_inactive", "Usuário inativo. Fale com o administrador.", 403);

            if (user.EmployeeId.HasValue)
                user.Employee = await _employeeRepo.GetEmployeeByIdAsync(user.EmployeeId.Value);

            await EmitirSessaoAsync(user);
            return user;
        }

        public async Task<User?> RefreshAsync(string refreshToken)
        {
            if (string.IsNullOrWhiteSpace(refreshToken)) return null;

            var atual = await _refreshRepo.GetByHashAsync(HashToken(refreshToken));
            if (atual == null) return null;

            if (atual.RevokedAt != null)
            {
                // Token já trocado sendo usado de novo: provável vazamento. Derruba todas as sessões do usuário.
                await _refreshRepo.RevokeAllForUserAsync(atual.UserId);
                return null;
            }

            if (atual.ExpiresAt <= DateTime.UtcNow) return null;

            var user = await _repo.GetUserByIdAsync(atual.UserId);
            if (user == null) return null;

            if (user.Active == false)
            {
                await _refreshRepo.RevokeAllForUserAsync(user.UserId);
                return null;
            }

            if (user.EmployeeId.HasValue)
                user.Employee = await _employeeRepo.GetEmployeeByIdAsync(user.EmployeeId.Value);

            var novo = await EmitirSessaoAsync(user);
            await _refreshRepo.RevokeAsync(atual.RefreshTokenId, novo.RefreshTokenId);
            return user;
        }

        public async Task LogoutAsync(string refreshToken)
        {
            if (string.IsNullOrWhiteSpace(refreshToken)) return;

            var token = await _refreshRepo.GetByHashAsync(HashToken(refreshToken));
            if (token != null)
                await _refreshRepo.RevokeAsync(token.RefreshTokenId, null);
        }

        /// <summary>Gera o JWT e um refresh token novo para o usuário; persiste só o hash do refresh.</summary>
        private async Task<RefreshToken> EmitirSessaoAsync(User user)
        {
            user.Token = GenerateJwtToken(user);
            user.Password = null;

            var valor = Convert.ToBase64String(System.Security.Cryptography.RandomNumberGenerator.GetBytes(64));
            var agora = DateTime.UtcNow;
            var registro = new RefreshToken
            {
                RefreshTokenId = Guid.NewGuid(),
                UserId = user.UserId,
                TokenHash = HashToken(valor),
                CreatedAt = agora,
                ExpiresAt = agora.AddDays(_jwtSettings.RefreshTokenDays)
            };
            await _refreshRepo.CreateAsync(registro);

            user.RefreshToken = valor;
            user.RefreshTokenExpiresAt = registro.ExpiresAt;
            return registro;
        }

        private static string HashToken(string value) =>
            Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(Encoding.UTF8.GetBytes(value)));

        public async Task<int> CreateUserAsync(User user)
        {
            if (user == null) throw new ArgumentNullException(nameof(user));
            if (string.IsNullOrWhiteSpace(user.Login)) throw new ArgumentException("Login é obrigatório.", nameof(user.Login));
            if (string.IsNullOrWhiteSpace(user.Password)) throw new ArgumentException("Password é obrigatório.", nameof(user.Password));
            ValidarSenha(user.Password, "password");

            user.Login = user.Login.Trim();
            await GarantirLoginUnicoAsync(user.Login, null);

            // Sem perfil: gerente, o acesso que todo usuário não-admin tinha antes dos perfis (desktop).
            user.ProfileId = await ValidarPerfilAsync(user.ProfileId ?? AccessProfiles.Gerente);
            user.Active ??= true;
            user.EmployeeId = await ValidarFuncionarioAsync(user.EmployeeId, null);

            // Hashear a senha antes de salvar
            user.Password = BCrypt.Net.BCrypt.HashPassword(user.Password);

            return await _repo.CreateUserAsync(user);
        }

        public async Task<int> UpdateUserAsync(User user)
        {
            if (user == null) throw new ArgumentNullException(nameof(user));
            if (user.UserId == Guid.Empty) throw new ArgumentException("UserId inválido.", nameof(user.UserId));

            var existing = await _repo.GetUserByIdAsync(user.UserId);
            if (existing == null) throw new ArgumentException("Usuário não encontrado.");

            if (!string.IsNullOrWhiteSpace(user.Login))
            {
                user.Login = user.Login.Trim();
                await GarantirLoginUnicoAsync(user.Login, user.UserId);
            }

            var trocouSenha = !string.IsNullOrWhiteSpace(user.Password);
            if (trocouSenha)
            {
                ValidarSenha(user.Password, "password");
                user.Password = BCrypt.Net.BCrypt.HashPassword(user.Password);
            }
            else
                user.Password = existing.Password;

            // Campos que o desktop não envia: vazio mantém o atual.
            user.ProfileId = user.ProfileId == null ? existing.ProfileId : await ValidarPerfilAsync(user.ProfileId);
            user.Active ??= existing.Active ?? true;

            // Funcionário vazio = sem vínculo (o usuário pode existir sem funcionário).
            user.EmployeeId = await ValidarFuncionarioAsync(user.EmployeeId, user.UserId);

            var deixaDeSerAdmin = user.ProfileId != AccessProfiles.Admin || user.Active == false;
            if (EhAdminAtivo(existing) && deixaDeSerAdmin)
                await GarantirOutroAdminAsync(existing.UserId);

            var affected = await _repo.UpdateUserAsync(user);
            _accessCache.InvalidateUser(user.UserId);

            if (user.Active == false || trocouSenha)
                await _refreshRepo.RevokeAllForUserAsync(user.UserId);

            return affected;
        }

        public async Task ResetPasswordAsync(Guid userId, string? newPassword)
        {
            ValidarSenha(newPassword, "newPassword");

            var user = await _repo.GetUserByIdAsync(userId)
                ?? throw new KeyNotFoundException("Usuário não encontrado.");

            user.Password = BCrypt.Net.BCrypt.HashPassword(newPassword);
            await _repo.UpdateUserAsync(user);
            await _refreshRepo.RevokeAllForUserAsync(userId);
        }

        private static void ValidarSenha(string? senha, string campo)
        {
            var problema = SenhaPolitica.Validar(senha);
            if (problema != null)
                throw new ArgumentException(problema, campo);
        }

        private async Task<string> ValidarPerfilAsync(string profileId)
        {
            var perfil = await _accessRepo.GetProfileAsync(profileId.Trim().ToLowerInvariant());
            if (perfil == null)
                throw new ArgumentException(
                    $"Perfil inválido. Use: {AccessProfiles.Admin}, {AccessProfiles.Gerente} ou {AccessProfiles.Vendedor}.", "profileId");
            return perfil.ProfileId;
        }

        /// <summary>Funcionário opcional; se informado, precisa existir e não ter outro usuário.</summary>
        private async Task<Guid?> ValidarFuncionarioAsync(Guid? employeeId, Guid? userId)
        {
            if (employeeId is not { } id || id == Guid.Empty)
                return null;

            if (await _employeeRepo.GetEmployeeByIdAsync(id) == null)
                throw new ArgumentException("Funcionário não encontrado.", "employeeId");

            var vinculado = await _accessRepo.FindUserByEmployeeAsync(id, userId);
            if (vinculado is { Exists: true })
                throw new BusinessException("employee_has_user",
                        $"Este funcionário já tem o usuário \u201c{vinculado.Name}\u201d.", field: "employeeId")
                    .With("userId", vinculado.Id)
                    .With("userLogin", vinculado.Name);

            return id;
        }

        private static bool EhAdminAtivo(User u) => u.ProfileId == AccessProfiles.Admin && u.Active != false;

        private async Task GarantirOutroAdminAsync(Guid userId)
        {
            if (await _accessRepo.CountOtherActiveAdminsAsync(userId) == 0)
                throw new BusinessException("last_admin",
                    "Este é o único Dono ativo. Defina outro usuário como Dono antes de rebaixar, desativar ou excluir este.");
        }

        private async Task GarantirLoginUnicoAsync(string login, Guid? userId)
        {
            var existente = await _repo.FindDuplicateLoginAsync(login.ToLowerInvariant(), userId);
            if (existente is { Exists: true })
                Duplicidade.Garantir(existente, "login", $"O login \u201c{existente.Name}\u201d já está em uso.");
        }

        public async Task<int> DeleteUserAsync(Guid userId)
        {
            if (userId == Guid.Empty) throw new ArgumentException("UserId inválido.", nameof(userId));

            var existing = await _repo.GetUserByIdAsync(userId);
            if (existing != null && EhAdminAtivo(existing))
                await GarantirOutroAdminAsync(userId);

            var affected = await _repo.DeleteUserAsync(userId);
            _accessCache.InvalidateUser(userId);
            return affected;
        }

        public async Task<bool> ChangeUserPasswordAsync(UserChangePasswordDto dto)
        {
            var validation = await _changePasswordValidator.ValidateAsync(dto);
            if (!validation.IsValid)
            {
                var erro = validation.Errors[0];
                throw new ArgumentException(erro.ErrorMessage, Campo(erro.PropertyName));
            }

            var user = await _repo.GetUserByIdAsync(dto.UserId);
            if (user == null)
                throw new ArgumentException("Usuário não encontrado.");

            if (string.IsNullOrEmpty(user.Password) || !BCrypt.Net.BCrypt.Verify(dto.OldPassword ?? "", user.Password))
                throw new ArgumentException("Senha antiga inválida.", "oldPassword");

            ValidarSenha(dto.NewPassword, "newPassword");
            if (BCrypt.Net.BCrypt.Verify(dto.NewPassword!, user.Password))
                throw new ArgumentException("A nova senha deve ser diferente da atual.", "newPassword");

            // atualiza senha
            user.Password = BCrypt.Net.BCrypt.HashPassword(dto.NewPassword);
            var affected = await _repo.UpdateUserAsync(user);
            return affected > 0;
        }

        private static string Campo(string propriedade) =>
            string.IsNullOrEmpty(propriedade) ? propriedade : char.ToLowerInvariant(propriedade[0]) + propriedade[1..];

        private string GenerateJwtToken(User user)
        {
            var claims = new List<Claim>
            {
                new Claim(JwtRegisteredClaimNames.Sub, user.UserId.ToString()),
                new Claim(JwtRegisteredClaimNames.UniqueName, user.Login ?? ""),
                // Perfil de acesso do usuário. As permissões são conferidas a cada requisição (PermissaoFilter).
                new Claim(ClaimTypes.Role, user.ProfileId ?? AccessProfiles.Gerente)
            };

            var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(_jwtSettings.Key));
            var creds = new SigningCredentials(key, SecurityAlgorithms.HmacSha256);

            var expires = DateTime.UtcNow.AddMinutes(_jwtSettings.ExpiresMinutes);

            var token = new JwtSecurityToken(
                issuer: _jwtSettings.Issuer,
                audience: _jwtSettings.Audience,
                claims: claims,
                expires: expires,
                signingCredentials: creds
            );

            return new JwtSecurityTokenHandler().WriteToken(token);
        }
    }
}
