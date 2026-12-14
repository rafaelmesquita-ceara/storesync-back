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
    public class SalePaymentsController : ControllerBase
    {
        private readonly ISalePaymentService _service;
        private readonly ILogger<SalePaymentsController> _logger;

        public SalePaymentsController(ISalePaymentService service, ILogger<SalePaymentsController> logger)
        {
            _service = service;
            _logger = logger;
        }

        [HttpGet]
        public async Task<IActionResult> GetAll([FromQuery] int limit = 50, [FromQuery] int offset = 0)
        {
            var result = await _service.GetAllSalePaymentsAsync(limit, offset);
            return Ok(result);
        }

        [HttpGet("by-sale/{saleId:guid}")]
        public async Task<IActionResult> GetBySaleId(Guid saleId)
        {
            var payments = await _service.GetBySaleIdAsync(saleId);
            return Ok(payments);
        }

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] SalePayment payment)
        {
            try
            {
                var affected = await _service.AddPaymentAsync(payment);
                if (affected <= 0)
                    return BadRequest("Não foi possível registrar o pagamento.");

                return CreatedAtAction(nameof(GetBySaleId), new { saleId = payment.SaleId }, payment);
            }
            catch (InvalidOperationException ex) when (ex is not BusinessException)
            {
                return BadRequest(ex.Message);
            }
        }

        [HttpDelete("{id:guid}")]
        public async Task<IActionResult> Delete(Guid id)
        {
            try
            {
                var affected = await _service.RemovePaymentAsync(id);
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
