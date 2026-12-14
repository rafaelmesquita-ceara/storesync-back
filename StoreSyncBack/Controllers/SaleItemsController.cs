using StoreSyncBack.Auth;
using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Controllers
{
    [Modulo(AccessModules.Vendas)]
    [ApiController]
    [Route("api/[controller]")]
    public class SaleItemsController : ControllerBase
    {
        private readonly ISaleItemService _service;
        private readonly ILogger<SaleItemsController> _logger;

        public SaleItemsController(ISaleItemService service, ILogger<SaleItemsController> logger)
        {
            _service = service;
            _logger = logger;
        }

        [HttpGet]
        public async Task<IActionResult> GetAll([FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            var list = await _service.GetAllSaleItemsAsync(limit, offset);
            return Ok(list);
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var item = await _service.GetSaleItemByIdAsync(id);
            if (item == null) return NotFound();
            return Ok(item);
        }

        [HttpGet("by-sale/{saleId:guid}")]
        public async Task<IActionResult> GetBySaleId(Guid saleId, [FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            var items = await _service.GetSaleItemsBySaleIdAsync(saleId, limit, offset);
            return Ok(items);
        }

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] SaleItem saleItem)
        {
            try
            {
                var affected = await _service.CreateSaleItemAsync(saleItem);
                if (affected <= 0)
                    return BadRequest("Não foi possível criar o item da venda.");

                return CreatedAtAction(nameof(GetById), new { id = saleItem.SaleItemId }, saleItem);
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                return BadRequest(ex.Message);
            }
        }

        [HttpPut("{id:guid}")]
        public async Task<IActionResult> Update(Guid id, [FromBody] SaleItem saleItem)
        {
            if (id != saleItem.SaleItemId)
                return BadRequest("Id do caminho diferente do corpo.");

            var affected = await _service.UpdateSaleItemAsync(saleItem);
            if (affected <= 0) return NotFound();
            return NoContent();
        }

        [HttpDelete("{id:guid}")]
        public async Task<IActionResult> Delete(Guid id)
        {
            try
            {
                var affected = await _service.DeleteSaleItemAsync(id);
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
