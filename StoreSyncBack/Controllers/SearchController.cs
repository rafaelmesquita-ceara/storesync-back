using Microsoft.AspNetCore.Mvc;
using SharedModels.Interfaces;

namespace StoreSyncBack.Controllers
{
    /// <summary>Busca global do app (command palette).</summary>
    [ApiController]
    [Route("api/[controller]")]
    public class SearchController : ControllerBase
    {
        private readonly IGlobalSearchService _service;

        public SearchController(IGlobalSearchService service)
        {
            _service = service;
        }

        /// <summary>
        /// Produtos (nome/código), clientes (nome/código/documento/telefone/e-mail) e vendas (referência/cliente).
        /// q com menos de 2 caracteres → listas vazias. types: products,clients,sales (vazio = todos). limit por tipo: padrão 5, máx. 20.
        /// </summary>
        [HttpGet]
        public async Task<IActionResult> Get([FromQuery] string? q, [FromQuery] string? types, [FromQuery] int limit = 5)
        {
            return Ok(await _service.SearchAsync(q, types, limit));
        }
    }
}
