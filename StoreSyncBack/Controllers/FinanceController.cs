using StoreSyncBack.Auth;
using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Controllers
{
    [Modulo(AccessModules.Financeiro)]
    [ApiController]
    [Route("api/[controller]")]
    public class FinanceController : ControllerBase
    {
        private readonly IFinanceService _service;

        public FinanceController(IFinanceService service)
        {
            _service = service;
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

        /// <summary>Prévia da exportação: quantidade de títulos e valor total com os mesmos filtros da lista.</summary>
        [HttpGet("export/preview")]
        public async Task<IActionResult> ExportPreview([FromQuery] FinanceFilter filter, [FromServices] IFinanceExportService export)
        {
            return Ok(await export.PreviewExportAsync(filter));
        }

        /// <summary>Exporta a lista filtrada: format=csv (Excel pt-BR, separador ;) ou pdf.</summary>
        [HttpGet("export")]
        public async Task<IActionResult> Export([FromQuery] FinanceFilter filter, [FromQuery] string? format,
            [FromServices] IFinanceExportService export)
        {
            var file = await export.ExportAsync(filter, format);
            return File(file.Content, file.ContentType, file.FileName);
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var finance = await _service.GetFinanceByIdAsync(id);
            if (finance == null) return NotFound();
            return Ok(finance);
        }

        /// <summary>Título original e todos os residuais gerados a partir dele, em ordem de criação.</summary>
        [HttpGet("{id:guid}/chain")]
        public async Task<IActionResult> GetChain(Guid id, [FromServices] IFinanceSettlementService settlement)
        {
            return Ok(await settlement.GetChainAsync(id));
        }

        /// <summary>Prévia da liquidação: status resultante, residual e texto de confirmação.</summary>
        [HttpGet("{id:guid}/settle-preview")]
        public async Task<IActionResult> SettlePreview(Guid id, [FromQuery] decimal amount,
            [FromServices] IFinanceSettlementService settlement)
        {
            return Ok(await settlement.PreviewSettleAsync(id, amount));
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
            var affected = await _service.DeleteFinanceAsync(id);
            if (affected <= 0) return NotFound();
            return NoContent();
        }

        [HttpPost("{id:guid}/settle")]
        public async Task<IActionResult> Settle(Guid id, [FromBody] SettleRequest request)
        {
            await _service.SettleAsync(id, request.SettledAmount, request.Note);
            return NoContent();
        }

        [HttpDelete("{id:guid}/settle")]
        public async Task<IActionResult> CancelSettlement(Guid id)
        {
            await _service.CancelSettlementAsync(id);
            return NoContent();
        }
    }

    public class SettleRequest
    {
        public decimal SettledAmount { get; set; }
        public string? Note { get; set; }
    }
}
