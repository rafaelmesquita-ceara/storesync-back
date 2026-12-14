using StoreSyncBack.Auth;
using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Controllers
{
    [Modulo(AccessModules.Comissoes)]
    [ApiController]
    [Route("api/[controller]")]
    public class CommissionsController : ControllerBase
    {
        private readonly ICommissionService _service;

        public CommissionsController(ICommissionService service)
        {
            _service = service;
        }

        /// <summary>Lista com filtros: employeeId, search (referência ou funcionário), from/to (período que encosta).</summary>
        [HttpGet]
        public async Task<IActionResult> GetAll([FromQuery] CommissionFilter filter, [FromServices] ICommissionQueryService queries,
            [FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            return Ok(await queries.SearchCommissionsAsync(filter, limit, offset));
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var commission = await _service.GetCommissionByIdAsync(id);
            if (commission == null) return NotFound();
            return Ok(commission);
        }

        [HttpGet("calculate")]
        public async Task<IActionResult> Calculate(
            [FromQuery] Guid employeeId,
            [FromQuery] DateTime startDate,
            [FromQuery] DateTime endDate)
        {
            var (totalSales, commissionRate, commissionValue) =
                await _service.CalculateAsync(employeeId, startDate, endDate);

            return Ok(new
            {
                totalSales,
                commissionRate,
                commissionValue
            });
        }

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] Commission commission)
        {
            // Sem reference → gerada em sequência e devolvida no corpo (00034)
            var affected = await _service.CreateCommissionAsync(commission);
            if (affected <= 0)
                return BadRequest("Não foi possível criar a comissão.");

            return CreatedAtAction(nameof(GetById), new { id = commission.CommissionId }, commission);
        }

        [HttpDelete("{id:guid}")]
        public async Task<IActionResult> Delete(Guid id)
        {
            var affected = await _service.DeleteCommissionAsync(id);
            if (affected <= 0) return NotFound();
            return NoContent();
        }
    }
}
