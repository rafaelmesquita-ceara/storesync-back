using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Auth;

namespace StoreSyncBack.Controllers
{
    /// <summary>Início (por perfil) e Dashboards (Geral, Vendas, Estoque, Financeiro).</summary>
    [ApiController]
    [Route("api/[controller]")]
    public class DashboardController : ControllerBase
    {
        private readonly IDashboardService _service;

        public DashboardController(IDashboardService service)
        {
            _service = service;
        }

        /// <summary>
        /// Início: tipo "loja" (quem vê o financeiro: vendas de hoje × ontem no mesmo horário, a receber hoje,
        /// a pagar vencido, últimas vendas) e/ou bloco do vendedor (minhas vendas, prévia da comissão do mês,
        /// vendas abertas, produtos acabando). Metas ficam nulas até existir o cadastro.
        /// </summary>
        [HttpGet("inicio")]
        public async Task<IActionResult> Inicio()
        {
            if (Acesso() is not { } acesso) return Unauthorized();
            return Ok(await _service.GetInicioAsync(acesso.UserId, acesso));
        }

        /// <summary>
        /// Aba (geral|vendas|estoque|financeiro) no período (hoje|7d|mes|ano; padrão mes), com variação contra o
        /// mesmo trecho do período anterior. A aba financeiro exige também acesso ao Financeiro.
        /// </summary>
        [Modulo(AccessModules.Dashboards)]
        [HttpGet("{aba}")]
        public async Task<IActionResult> Aba(string aba, [FromQuery] string? periodo)
        {
            if (Acesso() is not { } acesso) return Unauthorized();
            return Ok(await _service.GetAbaAsync(aba, periodo, acesso));
        }

        // O PermissaoFilter já carregou o acesso do usuário logado.
        private UserAccess? Acesso() => HttpContext.Items[typeof(UserAccess)] as UserAccess;
    }
}
