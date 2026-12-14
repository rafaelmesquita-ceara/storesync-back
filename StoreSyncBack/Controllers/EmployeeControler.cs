using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Authorization;
using StoreSyncBack.Auth;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class EmployeesController : ControllerBase
    {
        private readonly IEmployeeService _service;
        private readonly ILogger<EmployeesController> _logger;

        public EmployeesController(IEmployeeService service, ILogger<EmployeesController> logger)
        {
            _service = service;
            _logger = logger;
        }

        /// <summary>Lista com filtros: search (nome ou CPF), semUsuario=true (só quem não tem usuário).</summary>
        [HttpGet]
        public async Task<IActionResult> GetAll([FromQuery] EmployeeFilter filter, [FromServices] IEmployeeQueryService queries,
            [FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            return Ok(await queries.SearchEmployeesAsync(filter, limit, offset));
        }

        /// <summary>CPF já é de outro funcionário?</summary>
        [HttpGet("exists")]
        public async Task<IActionResult> Exists([FromQuery] string? cpf, [FromQuery] Guid? excludeId,
            [FromServices] IDuplicateCheckService checks)
        {
            return Ok(await checks.CheckEmployeeCpfAsync(cpf, excludeId));
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var emp = await _service.GetEmployeeByIdAsync(id);
            if (emp == null) return NotFound();
            return Ok(emp);
        }

        [Authorize(Policy = Policies.Admin)]

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] Employee employee)
        {
            var affected = await _service.CreateEmployeeAsync(employee);
            if (affected <= 0)
                return BadRequest("Não foi possível criar o funcionário.");

            return CreatedAtAction(nameof(GetById), new { id = employee.EmployeeId }, employee);
        }

        [Authorize(Policy = Policies.Admin)]

        [HttpPut("{id:guid}")]
        public async Task<IActionResult> Update(Guid id, [FromBody] Employee employee)
        {
            if (id != employee.EmployeeId)
                return BadRequest("Id do caminho diferente do corpo.");

            var affected = await _service.UpdateEmployeeAsync(employee);
            if (affected <= 0) return NotFound();
            return NoContent();
        }

        [Authorize(Policy = Policies.Admin)]

        [HttpDelete("{id:guid}")]
        public async Task<IActionResult> Delete(Guid id)
        {
            var affected = await _service.DeleteEmployeeAsync(id);
            if (affected <= 0) return NotFound();
            return NoContent();
        }
    }
}
