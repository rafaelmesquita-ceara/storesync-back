using StoreSyncBack.Auth;
using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Controllers
{
    [Modulo(AccessModules.Cadastros)]
    [ApiController]
    [Route("api/[controller]")]
    public class CategoriesController : ControllerBase
    {
        private readonly ICategoryService _service;
        private readonly ILogger<CategoriesController> _logger;

        public CategoriesController(ICategoryService service, ILogger<CategoriesController> logger)
        {
            _service = service;
            _logger = logger;
        }

        /// <summary>Lista com busca por nome; cada categoria traz productCount.</summary>
        [HttpGet]
        public async Task<IActionResult> GetAll([FromQuery] CategoryFilter filter, [FromServices] ICategoryQueryService queries,
            [FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            return Ok(await queries.SearchCategoriesAsync(filter, limit, offset));
        }

        /// <summary>Nome já usado (sem diferenciar maiúsculas)?</summary>
        [HttpGet("exists")]
        public async Task<IActionResult> Exists([FromQuery] string? name, [FromQuery] Guid? excludeId,
            [FromServices] IDuplicateCheckService checks)
        {
            return Ok(await checks.CheckCategoryNameAsync(name, excludeId));
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var cat = await _service.GetCategoryByIdAsync(id);
            if (cat == null) return NotFound();
            return Ok(cat);
        }

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] Category category)
        {
            try
            {
                var rows = await _service.CreateCategoryAsync(category);
                if (rows <= 0)
                    return BadRequest("Não foi possível criar a categoria.");

                // Retornar Created com localização
                return CreatedAtAction(nameof(GetById), new { id = category.CategoryId }, category);
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                _logger.LogWarning(ex, "Conflito ao criar categoria");
                return Conflict(ex.Message);
            }
        }

        [HttpPut("{id:guid}")]
        public async Task<IActionResult> Update(Guid id, [FromBody] Category category)
        {
            if (id != category.CategoryId)
                return BadRequest("Id do caminho diferente do corpo.");

            try
            {
                var rows = await _service.UpdateCategoryAsync(category);
                if (rows <= 0) return NotFound();
                return NoContent();
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                _logger.LogWarning(ex, "Conflito ao atualizar categoria");
                return Conflict(ex.Message);
            }
        }

        [HttpDelete("{id:guid}")]
        public async Task<IActionResult> Delete(Guid id)
        {
            var rows = await _service.DeleteCategoryAsync(id);
            if (rows <= 0) return NotFound();
            return NoContent();
        }
    }
}
