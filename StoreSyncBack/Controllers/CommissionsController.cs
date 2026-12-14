using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class CommissionsController : ControllerBase
    {
        private readonly ICommissionService _service;
        private readonly ILogger<CommissionsController> _logger;

        public CommissionsController(ICommissionService service, ILogger<CommissionsController> logger)
        {
            _service = service;
            _logger = logger;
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
            try
            {
                var affected = await _service.CreateCommissionAsync(commission);
                if (affected <= 0)
                    return BadRequest("Não foi possível criar a comissão.");

                return CreatedAtAction(nameof(GetById), new { id = commission.CommissionId }, commission);
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                _logger.LogWarning(ex, "Regra de negócio CreateCommission violada");
                return UnprocessableEntity(ex.Message);
            }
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
