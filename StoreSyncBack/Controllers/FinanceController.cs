using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class FinanceController : ControllerBase
    {
        private readonly IFinanceService _service;
        private readonly ILogger<FinanceController> _logger;

        public FinanceController(IFinanceService service, ILogger<FinanceController> logger)
        {
            _service = service;
            _logger = logger;
        }

        /// <summary>Lista com filtros: type, status (pode repetir), from/to (vencimento), search (referência ou descrição), prazo (vencidos|hoje|proximos7).</summary>
        [HttpGet]
        public async Task<IActionResult> GetAll([FromQuery] FinanceFilter filter, [FromServices] IFinanceQueryService queries,
            [FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            return Ok(await queries.SearchFinanceAsync(filter, limit, offset));
        }

        /// <summary>Cards da visão: vencidos, vence hoje, próximos 7 dias e total em aberto (só títulos Abertos).</summary>
        [HttpGet("summary")]
        public async Task<IActionResult> GetSummary([FromQuery] int? type, [FromServices] IFinanceQueryService queries)
        {
            return Ok(await queries.GetFinanceSummaryAsync(type));
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var finance = await _service.GetFinanceByIdAsync(id);
            if (finance == null) return NotFound();
            return Ok(finance);
        }

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] Finance finance)
        {
            var affected = await _service.CreateFinanceAsync(finance);
            if (affected <= 0)
                return BadRequest("Não foi possível criar o registro financeiro.");

            return CreatedAtAction(nameof(GetById), new { id = finance.FinanceId }, finance);
        }

        [HttpPut("{id:guid}")]
        public async Task<IActionResult> Update(Guid id, [FromBody] Finance finance)
        {
            if (id != finance.FinanceId)
                return BadRequest("Id do caminho diferente do corpo.");

            var affected = await _service.UpdateFinanceAsync(finance);
            if (affected <= 0) return NotFound();
            return NoContent();
        }

        [HttpDelete("{id:guid}")]
        public async Task<IActionResult> Delete(Guid id)
        {
            try
            {
                var affected = await _service.DeleteFinanceAsync(id);
                if (affected <= 0) return NotFound();
                return NoContent();
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                _logger.LogWarning(ex, "Operação inválida ao deletar finance");
                return BadRequest(ex.Message);
            }
            catch (KeyNotFoundException ex)
            {
                _logger.LogWarning(ex, "Finance não encontrado ao deletar");
                return NotFound(ex.Message);
            }
        }

        [HttpPost("{id:guid}/settle")]
        public async Task<IActionResult> Settle(Guid id, [FromBody] SettleRequest request)
        {
            try
            {
                await _service.SettleAsync(id, request.SettledAmount, request.Note);
                return NoContent();
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                _logger.LogWarning(ex, "Operação inválida ao liquidar finance");
                return BadRequest(ex.Message);
            }
            catch (KeyNotFoundException ex)
            {
                _logger.LogWarning(ex, "Finance não encontrado ao liquidar");
                return NotFound(ex.Message);
            }
        }

        [HttpDelete("{id:guid}/settle")]
        public async Task<IActionResult> CancelSettlement(Guid id)
        {
            try
            {
                await _service.CancelSettlementAsync(id);
                return NoContent();
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                _logger.LogWarning(ex, "Operação inválida ao cancelar liquidação");
                return BadRequest(ex.Message);
            }
            catch (KeyNotFoundException ex)
            {
                _logger.LogWarning(ex, "Finance não encontrado ao cancelar liquidação");
                return NotFound(ex.Message);
            }
        }
    }

    public class SettleRequest
    {
        public decimal SettledAmount { get; set; }
        public string? Note { get; set; }
    }
}
