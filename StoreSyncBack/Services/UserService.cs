using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.Tokens;
using SharedModels;
using SharedModels.Interfaces;
using FluentValidation;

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

    public class UserService : IUserService, IUserSessionService, IUserQueryService
    {
        private readonly IUserRepository _repo;
        private readonly IEmployeeRepository _employeeRepo;
        private readonly IRefreshTokenRepository _refreshRepo;
        private readonly JwtSettings _jwtSettings;
        private readonly IValidator<UserLoginDto> _loginValidator;
        private readonly IValidator<UserChangePasswordDto> _changePasswordValidator;

        public UserService(
            IUserRepository repo,
            IEmployeeRepository employeeRepo,
            IRefreshTokenRepository refreshRepo,
            IOptions<JwtSettings> jwtOptions,
            IValidator<UserLoginDto> loginValidator,
            IValidator<UserChangePasswordDto> changePasswordValidator)
        {
            _repo = repo;
            _employeeRepo = employeeRepo;
            _refreshRepo = refreshRepo;
            _jwtSettings = jwtOptions.Value;
            _loginValidator = loginValidator;
            _changePasswordValidator = changePasswordValidator;
        }

        public Task<PaginatedResult<User>> GetAllUsersAsync(int limit = 50, int offset = 0) => _repo.GetAllUsersAsync(limit, offset);

        public Task<PaginatedResult<User>> SearchUsersAsync(UserFilter filter, int limit = 50, int offset = 0)
        {
            filter.Search = FiltroValidacao.Busca(filter.Search);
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

            // O funcionário precisa estar carregado antes do token: o papel (claim Role) vem dele.
            user.Employee = await _employeeRepo.GetEmployeeByIdAsync(user.EmployeeId!.Value);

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

            user.Login = user.Login.Trim();
            await GarantirLoginUnicoAsync(user.Login, null);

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

            if (string.IsNullOrWhiteSpace(user.Password))
                user.Password = existing.Password;
            else
                user.Password = BCrypt.Net.BCrypt.HashPassword(user.Password);

            if (!user.EmployeeId.HasValue || user.EmployeeId == Guid.Empty)
                user.EmployeeId = existing.EmployeeId;

            return await _repo.UpdateUserAsync(user);
        }

        private async Task GarantirLoginUnicoAsync(string login, Guid? userId)
        {
            var existente = await _repo.FindDuplicateLoginAsync(login.ToLowerInvariant(), userId);
            if (existente is { Exists: true })
                Duplicidade.Garantir(existente, "login", $"O login \u201c{existente.Name}\u201d já está em uso.");
        }

        public Task<int> DeleteUserAsync(Guid userId)
        {
            if (userId == Guid.Empty) throw new ArgumentException("UserId inválido.", nameof(userId));
            return _repo.DeleteUserAsync(userId);
        }

        public async Task<bool> ChangeUserPasswordAsync(UserChangePasswordDto dto)
        {
            var validation = await _changePasswordValidator.ValidateAsync(dto);
            if (!validation.IsValid)
                throw new ArgumentException(string.Join("; ", validation.Errors.Select(e => e.ErrorMessage)));

            var user = await _repo.GetUserByIdAsync(dto.UserId);
            if (user == null)
                throw new ArgumentException("Usuário não encontrado.");

            if (string.IsNullOrEmpty(user.Password) || !BCrypt.Net.BCrypt.Verify(dto.OldPassword ?? "", user.Password))
                throw new ArgumentException("Senha antiga inválida.");

            // atualiza senha
            user.Password = BCrypt.Net.BCrypt.HashPassword(dto.NewPassword);
            var affected = await _repo.UpdateUserAsync(user);
            return affected > 0;
        }

        private string GenerateJwtToken(User user)
        {
            var claims = new List<Claim>
            {
                new Claim(JwtRegisteredClaimNames.Sub, user.UserId.ToString()),
                new Claim(JwtRegisteredClaimNames.UniqueName, user.Login ?? ""),
                new Claim(ClaimTypes.Role, user.Employee?.Role ?? "User")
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
