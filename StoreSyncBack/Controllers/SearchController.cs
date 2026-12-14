using Microsoft.AspNetCore.Mvc;
using SharedModels;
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
            return Ok(await _service.SearchAsync(q, types, limit, TiposPermitidos()));
        }

        /// <summary>Produtos e clientes pedem Cadastros; vendas pedem Vendas (pelo menos Ver).</summary>
        private IReadOnlyCollection<string>? TiposPermitidos()
        {
            if (HttpContext.Items[typeof(UserAccess)] is not UserAccess acesso)
                return null;

            var tipos = new List<string>();
            if (acesso.Nivel(AccessModules.Cadastros) >= AccessLevel.Ver)
            {
                tipos.Add(GlobalSearchTypes.Products);
                tipos.Add(GlobalSearchTypes.Clients);
            }
            if (acesso.Nivel(AccessModules.Vendas) >= AccessLevel.Ver)
                tipos.Add(GlobalSearchTypes.Sales);
            return tipos;
        }
    }
}
