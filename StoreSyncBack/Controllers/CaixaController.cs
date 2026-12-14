using StoreSyncBack.Auth;
using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Services;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Controllers
{
    [Modulo(AccessModules.Caixa)]
    [ApiController]
    [Route("api/[controller]")]
    public class CaixaController : ControllerBase
    {
        private readonly ICaixaService _service;
        private readonly ILogger<CaixaController> _logger;

        public CaixaController(ICaixaService service, ILogger<CaixaController> logger)
        {
            _service = service;
            _logger = logger;
        }

        /// <summary>Lista com filtros: status, comDiferenca=true, from/to (abertura). Caixa aberto traz o total de vendas ao vivo.</summary>
        [HttpGet]
        public async Task<IActionResult> GetAll([FromQuery] CaixaFilter filter, [FromServices] ICaixaQueryService queries,
            [FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            return Ok(await queries.SearchAsync(filter, limit, offset));
        }

        /// <summary>Cabeçalho da lista: quantidade, vendas e soma das diferenças (sobras − faltas) do filtro.</summary>
        [HttpGet("summary")]
        public async Task<IActionResult> GetSummary([FromQuery] CaixaFilter filter, [FromServices] ICaixaQueryService queries)
        {
            return Ok(await queries.GetListSummaryAsync(filter));
        }

        // O PDV precisa saber se há caixa aberto: basta ver Vendas.
        [Modulo(AccessModules.Vendas)]
        [HttpGet("aberto")]
        public async Task<IActionResult> GetAberto()
        {
            var caixa = await _service.GetCaixaAbertoAsync();
            if (caixa == null) return NoContent();
            return Ok(caixa);
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var caixa = await _service.GetByIdAsync(id);
            if (caixa == null) return NotFound();
            return Ok(caixa);
        }

        [HttpPost]
        public async Task<IActionResult> Abrir([FromBody] AbrirCaixaRequest request)
        {
            try
            {
                var caixa = await _service.AbrirCaixaAsync(request.ValorAbertura);
                return CreatedAtAction(nameof(GetById), new { id = caixa.CaixaId }, caixa);
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                _logger.LogWarning(ex, "Conflito ao abrir caixa");
                return Conflict(ex.Message);
            }
        }

        [HttpPost("{id:guid}/fechar")]
        public async Task<IActionResult> Fechar(Guid id, [FromBody] FecharCaixaRequest request)
        {
            try
            {
                await _service.FecharCaixaAsync(id, request.ValorFechamento, request.Observacao);
                return NoContent();
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                _logger.LogWarning(ex, "Conflito ao fechar caixa");
                return BadRequest(ex.Message);
            }
        }

        [HttpPost("{id:guid}/movimentacao")]
        public async Task<IActionResult> AddMovimentacao(Guid id, [FromBody] AddMovimentacaoRequest request)
        {
            try
            {
                await _service.AddMovimentacaoAsync(id, request.Tipo, request.Descricao, request.Valor);
                return NoContent();
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                _logger.LogWarning(ex, "Conflito ao registrar movimentação");
                return BadRequest(ex.Message);
            }
        }

        [HttpGet("{id:guid}/report/pdf")]
        public async Task<IActionResult> GetPdf(Guid id, [FromServices] CaixaPdfReportService reportService)
        {
            try
            {
                var bytes = await _service.GerarRelatorioPdfAsync(id);
                return File(bytes, "application/pdf", $"Relatorio_Caixa_{DateTime.Now:yyyyMMdd_HHmm}.pdf");
            }
            catch (ArgumentException ex)
            {
                return NotFound(ex.Message);
            }
        }
    }

    public record AbrirCaixaRequest(decimal ValorAbertura);
    public record FecharCaixaRequest(decimal ValorFechamento, string? Observacao = null);
    public record AddMovimentacaoRequest(int Tipo, string? Descricao, decimal Valor);
}
