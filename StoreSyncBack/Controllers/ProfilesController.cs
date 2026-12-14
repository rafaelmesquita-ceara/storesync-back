using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Auth;

namespace StoreSyncBack.Controllers
{
    /// <summary>Perfis de acesso: Dono/admin (fixo), Gerente e Vendedor, com permissão por módulo.</summary>
    [ApiController]
    [Route("api/[controller]")]
    public class ProfilesController : ControllerBase
    {
        private readonly IAccessService _service;

        public ProfilesController(IAccessService service)
        {
            _service = service;
        }

        /// <summary>Perfis com descrição e permissões (módulo → 0 Nada, 1 Ver, 2 Tudo). Todos os módulos vêm preenchidos.</summary>
        [Modulo(AccessModules.Usuarios)]
        [HttpGet]
        public async Task<IActionResult> GetAll()
        {
            return Ok(await _service.GetProfilesAsync());
        }

        /// <summary>Altera as permissões de Gerente ou Vendedor. Admin é fixo; "usuarios" vai no máximo até Ver.</summary>
        [ApenasAdmin]
        [HttpPut("{id}")]
        public async Task<IActionResult> Update(string id, [FromBody] AccessProfileUpdate update)
        {
            return Ok(await _service.UpdateProfileAsync(id, update));
        }
    }
}
