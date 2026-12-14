using StoreSyncBack.Auth;
using Microsoft.AspNetCore.Mvc;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Controllers
{
    [Modulo(AccessModules.Cadastros)]
    [ApiController]
    [Route("api/[controller]")]
    public class ClientsController : ControllerBase
    {
        private readonly IClientService _service;
        private readonly ILogger<ClientsController> _logger;

        public ClientsController(IClientService service, ILogger<ClientsController> logger)
        {
            _service = service;
            _logger = logger;
        }

        /// <summary>Lista com filtros: search (nome, código, CPF/CNPJ, telefone, e-mail), status, sort (name|-name|recent).</summary>
        [HttpGet]
        public async Task<IActionResult> GetAll([FromQuery] ClientFilter filter, [FromServices] IClientQueryService queries,
            [FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            return Ok(await queries.SearchClientsAsync(filter, limit, offset));
        }

        /// <summary>CPF/CNPJ (com ou sem máscara) ou e-mail já é de outro cliente? Informe um dos dois.</summary>
        [HttpGet("exists")]
        public async Task<IActionResult> Exists([FromQuery] string? cpfCnpj, [FromQuery] string? email, [FromQuery] Guid? excludeId,
            [FromServices] IDuplicateCheckService checks)
        {
            return Ok(string.IsNullOrWhiteSpace(cpfCnpj)
                ? await checks.CheckClientEmailAsync(email, excludeId)
                : await checks.CheckClientDocumentAsync(cpfCnpj, excludeId));
        }

        /// <summary>Total comprado, nº de compras, ticket médio e última compra (vendas finalizadas).</summary>
        [HttpGet("{id:guid}/summary")]
        public async Task<IActionResult> GetSummary(Guid id, [FromServices] IClientSummaryService summaries)
        {
            return Ok(await summaries.GetClientSummaryAsync(id));
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var client = await _service.GetClientByIdAsync(id);
            if (client == null) return NotFound();
            return Ok(client);
        }

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] Client client)
        {
            var affected = await _service.CreateClientAsync(client);
            if (affected <= 0)
                return BadRequest("Não foi possível criar o cliente.");

            return CreatedAtAction(nameof(GetById), new { id = client.ClientId }, client);
        }

        [HttpPut("{id:guid}")]
        public async Task<IActionResult> Update(Guid id, [FromBody] Client client)
        {
            if (id != client.ClientId)
                return BadRequest("Id do caminho diferente do corpo.");

            var affected = await _service.UpdateClientAsync(client);
            if (affected <= 0) return NotFound();
            return NoContent();
        }

        [HttpDelete("{id:guid}")]
        public async Task<IActionResult> Delete(Guid id)
        {
            var affected = await _service.DeleteClientAsync(id);
            if (affected <= 0) return NotFound();
            return NoContent();
        }
    }
}
