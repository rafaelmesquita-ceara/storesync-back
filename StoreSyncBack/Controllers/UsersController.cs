using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;
using FluentValidation;
using Microsoft.AspNetCore.Authorization;
using StoreSyncBack.Auth;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class UsersController : ControllerBase
    {
        private readonly IUserService _service;
        private readonly IUserSessionService _sessionService;
        private readonly IEmployeeService _employeeService;
        private readonly IValidator<UserLoginDto> _loginValidator;
        private readonly ILogger<UsersController> _logger;

        public UsersController(
            IUserService service,
            IUserSessionService sessionService,
            IEmployeeService employeeService,
            IValidator<UserLoginDto> loginValidator,
            ILogger<UsersController> logger)
        {
            _service = service;
            _sessionService = sessionService;
            _employeeService = employeeService;
            _loginValidator = loginValidator;
            _logger = logger;
        }

        /// <summary>Lista com busca por login ou nome do funcionário, profile (admin|gerente|vendedor) e active; traz o funcionário vinculado.</summary>
        [Modulo(AccessModules.Usuarios)]
        [HttpGet]
        public async Task<IActionResult> GetAll([FromQuery] UserFilter filter, [FromServices] IUserQueryService queries,
            [FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            var usersResult = await queries.SearchUsersAsync(filter, limit, offset);
            // não retornar senha no payload
            foreach (var u in usersResult.Items) u.Password = null;
            return Ok(usersResult);
        }

        /// <summary>Login já em uso (sem diferenciar maiúsculas)?</summary>
        [Modulo(AccessModules.Usuarios)]
        [HttpGet("exists")]
        public async Task<IActionResult> Exists([FromQuery] string? login, [FromQuery] Guid? excludeId,
            [FromServices] IDuplicateCheckService checks)
        {
            return Ok(await checks.CheckUserLoginAsync(login, excludeId));
        }

        [Modulo(AccessModules.Usuarios)]
        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var user = await _service.GetUserByIdAsync(id);
            if (user == null) return NotFound();
            user.Password = null;
            return Ok(user);
        }

        [AllowAnonymous]
        [HttpPost("login")]
        public async Task<IActionResult> Login([FromBody] UserLoginDto dto)
        {
            var validate = await _loginValidator.ValidateAsync(dto);
            if (!validate.IsValid) return BadRequest(validate.Errors.Select(e => e.ErrorMessage));

            var user = await _service.Login(dto);
            if (user == null) return Unauthorized("Login ou senha inválidos.");
            
            return Ok(user);
        }

        /// <summary>Troca o refresh token por um novo par (JWT + refresh). O token antigo deixa de valer.</summary>
        [AllowAnonymous]
        [HttpPost("refresh")]
        public async Task<IActionResult> Refresh([FromBody] RefreshTokenRequest request)
        {
            var user = await _sessionService.RefreshAsync(request?.RefreshToken ?? "");
            if (user == null) return Unauthorized("Sessão expirada. Entre novamente.");
            return Ok(user);
        }

        /// <summary>Encerra a sessão do aparelho revogando o refresh token. Responde 204 mesmo se ele já não existir.</summary>
        [AllowAnonymous]
        [HttpPost("logout")]
        public async Task<IActionResult> Logout([FromBody] RefreshTokenRequest request)
        {
            await _sessionService.LogoutAsync(request?.RefreshToken ?? "");
            return NoContent();
        }

        /// <summary>Usuário logado com funcionário, perfil e permissões (módulo → 0 Nada, 1 Ver, 2 Tudo), para o app montar menu e cadeados.</summary>
        [HttpGet("me")]
        public async Task<IActionResult> Me([FromServices] IAccessService access)
        {
            var userId = User.GetUserId();
            if (userId == null) return Unauthorized();

            var user = await _service.GetUserByIdAsync(userId.Value);
            if (user == null) return Unauthorized();

            user.Password = null;
            if (user.EmployeeId.HasValue)
                user.Employee = await _employeeService.GetEmployeeByIdAsync(user.EmployeeId.Value);
            user.Permissions = (await access.GetUserAccessAsync(user.UserId))?.Permissions;
            return Ok(user);
        }

        [ApenasAdmin]
        [HttpPost]
        public async Task<IActionResult> Create([FromBody] User user)
        {
            var affected = await _service.CreateUserAsync(user);
            if (affected <= 0) return BadRequest("Não foi possível criar o usuário.");
            user.Password = null;
            return CreatedAtAction(nameof(GetById), new { id = user.UserId }, user);
        }

        [ApenasAdmin]
        [HttpPut("{id:guid}")]
        public async Task<IActionResult> Update(Guid id, [FromBody] User user)
        {
            if (id != user.UserId) return BadRequest("Id do caminho diferente do corpo.");

            var affected = await _service.UpdateUserAsync(user);
            if (affected <= 0) return NotFound();
            return NoContent();
        }

        [ApenasAdmin]
        [HttpDelete("{id:guid}")]
        public async Task<IActionResult> Delete(Guid id)
        {
            if (User.GetUserId() == id)
                throw new BusinessException("user_self", "Você não pode excluir o próprio usuário.");

            var affected = await _service.DeleteUserAsync(id);
            if (affected <= 0) return NotFound();
            return NoContent();
        }

        /// <summary>Redefinição de senha pelo Dono (≥ 8, letras e números). Derruba as sessões do usuário.</summary>
        [ApenasAdmin]
        [HttpPost("{id:guid}/reset-password")]
        public async Task<IActionResult> ResetPassword(Guid id, [FromBody] ResetPasswordRequest request,
            [FromServices] IUserAdminService admin)
        {
            await admin.ResetPasswordAsync(id, request?.NewPassword);
            return NoContent();
        }

        /// <summary>Troca a própria senha: pede a atual; nova com 8 ou mais caracteres, letras e números, diferente da atual.</summary>
        [HttpPost("change-password")]
        public async Task<IActionResult> ChangePassword([FromBody] UserChangePasswordDto dto)
        {
            // Sempre a senha do próprio usuário logado: o UserId do corpo é ignorado.
            var userId = User.GetUserId();
            if (userId == null) return Unauthorized();
            dto.UserId = userId.Value;

            // Validação no service: o erro sai com o campo (oldPassword, newPassword, confirmPassword).
            var ok = await _service.ChangeUserPasswordAsync(dto);
            if (!ok) return BadRequest("Não foi possível alterar a senha.");
            return NoContent();
        }
    }
}
