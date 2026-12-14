using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class ProductsController : ControllerBase
    {
        private readonly IProductService _service;
        private readonly ILogger<ProductsController> _logger;

        public ProductsController(IProductService service, ILogger<ProductsController> logger)
        {
            _service = service;
            _logger = logger;
        }

        /// <summary>Lista com filtros: search (nome ou código), categoryId, estoque (baixo|zerado), sort (name|-name|price|-price|stock|-stock|recent).</summary>
        [HttpGet]
        public async Task<IActionResult> GetAll([FromQuery] ProductFilter filter, [FromServices] IProductQueryService queries,
            [FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            return Ok(await queries.SearchProductsAsync(filter, limit, offset));
        }

        /// <summary>Contagens dos chips (total, baixo, zerado) para a mesma busca/categoria.</summary>
        [HttpGet("summary")]
        public async Task<IActionResult> GetSummary([FromQuery] ProductFilter filter, [FromServices] IProductQueryService queries)
        {
            return Ok(await queries.GetProductSummaryAsync(filter));
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var product = await _service.GetProductByIdAsync(id);
            if (product == null) return NotFound();
            return Ok(product);
        }

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] Product product)
        {
            var affected = await _service.CreateProductAsync(product);
            if (affected <= 0)
                return BadRequest("Não foi possível criar o produto.");

            return CreatedAtAction(nameof(GetById), new { id = product.ProductId }, product);
        }

        [HttpPut("{id:guid}")]
        public async Task<IActionResult> Update(Guid id, [FromBody] Product product)
        {
            if (id != product.ProductId)
                return BadRequest("Id do caminho diferente do corpo.");

            var affected = await _service.UpdateProductAsync(product);
            if (affected <= 0) return NotFound();
            return NoContent();
        }

        [HttpDelete("{id:guid}")]
        public async Task<IActionResult> Delete(Guid id)
        {
            var affected = await _service.DeleteProductAsync(id);
            if (affected <= 0) return NotFound();
            return NoContent();
        }
    }
}
