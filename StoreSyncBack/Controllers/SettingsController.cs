using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Auth;

namespace StoreSyncBack.Controllers
{
    /// <summary>Configurações da loja: meta diária de vendas e estoque baixo padrão.</summary>
    [ApiController]
    [Route("api/[controller]")]
    public class SettingsController : ControllerBase
    {
        private readonly ISettingsService _service;

        public SettingsController(ISettingsService service)
        {
            _service = service;
        }

        [HttpGet]
        public async Task<IActionResult> Get()
        {
            return Ok(await _service.GetAsync());
        }

        /// <summary>Só o Dono. metaDiariaLoja nula ou zero = sem meta; estoqueLimiteBaixo de 0 a 100.000.</summary>
        [ApenasAdmin]
        [HttpPut]
        public async Task<IActionResult> Update([FromBody] StoreSettings settings)
        {
            return Ok(await _service.UpdateAsync(settings));
        }
    }
}
