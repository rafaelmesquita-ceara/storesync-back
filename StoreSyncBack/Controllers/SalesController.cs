using StoreSyncBack.Auth;
using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Services;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Controllers
{
    [Modulo(AccessModules.Vendas)]
    [ApiController]
    [Route("api/[controller]")]
    public class SalesController : ControllerBase
    {
        private readonly ISaleService _service;
        private readonly ILogger<SalesController> _logger;

        public SalesController(ISaleService service, ILogger<SalesController> logger)
        {
            _service = service;
            _logger = logger;
        }

        /// <summary>Lista com filtros: search (referência ou cliente), from, to, status, employeeId, clientId, caixaId, sort (date|-date|total|-total).</summary>
        [HttpGet]
        public async Task<IActionResult> GetAll([FromQuery] SaleFilter filter, [FromServices] ISaleQueryService queries,
            [FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            return Ok(await queries.SearchSalesAsync(filter, limit, offset));
        }

        /// <summary>Totais do mesmo filtro da lista (canceladas não entram no total nem no ticket médio).</summary>
        [HttpGet("summary")]
        public async Task<IActionResult> GetSummary([FromQuery] SaleFilter filter, [FromServices] ISaleQueryService queries)
        {
            return Ok(await queries.GetSalesSummaryAsync(filter));
        }

        [HttpGet("report/pdf")]
        public async Task<IActionResult> GetPdfReport(
            [FromQuery] DateTime startDate, 
            [FromQuery] DateTime endDate, 
            [FromServices] SalesPdfReportService reportService,
            [FromServices] ISaleRepository saleRepository)
        {
            var sales = await saleRepository.GetSalesByPeriodAsync(startDate, endDate);
            var pdfBytes = reportService.GenerateSalesReport(sales, startDate, endDate);
            return File(pdfBytes, "application/pdf", $"Relatorio_Vendas_{DateTime.Now:yyyyMMdd_HHmm}.pdf");
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var sale = await _service.GetSaleByIdAsync(id);
            if (sale == null) return NotFound();
            return Ok(sale);
        }

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] Sale sale)
        {
            var affected = await _service.CreateSaleAsync(sale);
            if (affected <= 0)
                return BadRequest("Não foi possível registrar a venda.");

            return CreatedAtAction(nameof(GetById), new { id = sale.SaleId }, sale);
        }

        [HttpPut("{id:guid}")]
        public async Task<IActionResult> Update(Guid id, [FromBody] Sale sale)
        {
            if (id != sale.SaleId)
                return BadRequest("Id do caminho diferente do corpo.");

            try
            {
                var affected = await _service.UpdateSaleAsync(sale);
                if (affected <= 0) return NotFound();
                return NoContent();
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                return BadRequest(ex.Message);
            }
        }

        [HttpPost("{id:guid}/finalize")]
        public async Task<IActionResult> Finalize(Guid id)
        {
            try
            {
                var affected = await _service.FinalizeSaleAsync(id);
                if (affected <= 0) return NotFound();
                return NoContent();
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                return BadRequest(ex.Message);
            }
        }

        [HttpPost("{id:guid}/cancel")]
        public async Task<IActionResult> Cancel(Guid id)
        {
            try
            {
                var affected = await _service.CancelSaleAsync(id);
                if (affected <= 0) return NotFound();
                return NoContent();
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                return BadRequest(ex.Message);
            }
        }
    }
}
