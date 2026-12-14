using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;
using FluentValidation;
using Microsoft.AspNetCore.Authorization;
using StoreSyncBack.Auth;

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
        private readonly IValidator<UserChangePasswordDto> _changeValidator;
        private readonly ILogger<UsersController> _logger;

        public UsersController(
            IUserService service,
            IUserSessionService sessionService,
            IEmployeeService employeeService,
            IValidator<UserLoginDto> loginValidator,
            IValidator<UserChangePasswordDto> changeValidator,
            ILogger<UsersController> logger)
        {
            _service = service;
            _sessionService = sessionService;
            _employeeService = employeeService;
            _loginValidator = loginValidator;
            _changeValidator = changeValidator;
            _logger = logger;
        }

        /// <summary>Lista com busca por login ou nome do funcionário; traz o funcionário vinculado.</summary>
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
        [HttpGet("exists")]
        public async Task<IActionResult> Exists([FromQuery] string? login, [FromQuery] Guid? excludeId,
            [FromServices] IDuplicateCheckService checks)
        {
            return Ok(await checks.CheckUserLoginAsync(login, excludeId));
        }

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

        /// <summary>Usuário logado (com funcionário e papel), para o app montar menu e permissões.</summary>
        [HttpGet("me")]
        public async Task<IActionResult> Me()
        {
            var userId = User.GetUserId();
            if (userId == null) return Unauthorized();

            var user = await _service.GetUserByIdAsync(userId.Value);
            if (user == null) return Unauthorized();

            user.Password = null;
            if (user.EmployeeId.HasValue)
                user.Employee = await _employeeService.GetEmployeeByIdAsync(user.EmployeeId.Value);
            return Ok(user);
        }

        [Authorize(Policy = Policies.Admin)]
        [HttpPost]
        public async Task<IActionResult> Create([FromBody] User user)
        {
            var affected = await _service.CreateUserAsync(user);
            if (affected <= 0) return BadRequest("Não foi possível criar o usuário.");
            user.Password = null;
            return CreatedAtAction(nameof(GetById), new { id = user.UserId }, user);
        }

        [Authorize(Policy = Policies.Admin)]
        [HttpPut("{id:guid}")]
        public async Task<IActionResult> Update(Guid id, [FromBody] User user)
        {
            if (id != user.UserId) return BadRequest("Id do caminho diferente do corpo.");

            var affected = await _service.UpdateUserAsync(user);
            if (affected <= 0) return NotFound();
            return NoContent();
        }

        [Authorize(Policy = Policies.Admin)]
        [HttpDelete("{id:guid}")]
        public async Task<IActionResult> Delete(Guid id)
        {
            var affected = await _service.DeleteUserAsync(id);
            if (affected <= 0) return NotFound();
            return NoContent();
        }

        [HttpPost("change-password")]
        public async Task<IActionResult> ChangePassword([FromBody] UserChangePasswordDto dto)
        {
            // Sempre a senha do próprio usuário logado: o UserId do corpo é ignorado.
            var userId = User.GetUserId();
            if (userId == null) return Unauthorized();
            dto.UserId = userId.Value;

            var validate = await _changeValidator.ValidateAsync(dto);
            if (!validate.IsValid) return BadRequest(validate.Errors.Select(e => e.ErrorMessage));

            var ok = await _service.ChangeUserPasswordAsync(dto);
            if (!ok) return BadRequest("Não foi possível alterar a senha.");
            return NoContent();
        }
    }
}
