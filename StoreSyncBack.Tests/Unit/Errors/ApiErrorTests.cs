using System.Text.Json;
using FluentAssertions;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Abstractions;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.AspNetCore.Routing;
using Npgsql;
using StoreSyncBack.Errors;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Errors
{
    public class ApiErrorTests
    {
        #region ApiErrorMapper

        [Fact]
        public void Map_BusinessException_PreservaStatusCodigoEExtensoes()
        {
            var ex = new BusinessException("category_in_use", "Categoria tem 3 produtos.", status: 409)
                .With("productCount", 3);

            var error = ApiErrorMapper.Map(ex);

            error.Status.Should().Be(409);
            error.Code.Should().Be("category_in_use");
            error.Message.Should().Be("Categoria tem 3 produtos.");
            error.Extensions["productCount"].Should().Be(3);
        }

        [Fact]
        public void Map_KeyNotFoundException_Retorna404()
        {
            var error = ApiErrorMapper.Map(new KeyNotFoundException("Registro não encontrado."));

            error.Status.Should().Be(404);
            error.Code.Should().Be("not_found");
            error.Message.Should().Be("Registro não encontrado.");
        }

        [Fact]
        public void Map_InvalidOperationException_Retorna409RegraDeNegocio()
        {
            var error = ApiErrorMapper.Map(new InvalidOperationException("Caixa fechado."));

            error.Status.Should().Be(409);
            error.Code.Should().Be("business_rule");
            error.Message.Should().Be("Caixa fechado.");
        }

        [Fact]
        public void Map_ArgumentException_Retorna400ComCampo()
        {
            var error = ApiErrorMapper.Map(new ArgumentException("Nome é obrigatório.", "Name"));

            error.Status.Should().Be(400);
            error.Code.Should().Be("validation");
            error.Message.Should().Be("Nome é obrigatório.");
            error.Field.Should().Be("Name");
        }

        [Fact]
        public void Map_PostgresUniqueViolation_Retorna409Duplicado()
        {
            var pg = new PostgresException("duplicate key", "ERROR", "ERROR", "23505", constraintName: "product_reference_key");

            var error = ApiErrorMapper.Map(pg);

            error.Status.Should().Be(409);
            error.Code.Should().Be("duplicate");
            error.Extensions["constraint"].Should().Be("product_reference_key");
            error.Message.Should().NotContain("duplicate key");
        }

        [Fact]
        public void Map_PostgresForeignKeyViolation_Retorna409EmUso()
        {
            var pg = new PostgresException("fk violation", "ERROR", "ERROR", "23503", constraintName: "sale_employee_id_fkey");

            var error = ApiErrorMapper.Map(pg);

            error.Status.Should().Be(409);
            error.Code.Should().Be("in_use");
        }

        [Fact]
        public void Map_ExcecaoDesconhecida_Retorna500SemVazarDetalhes()
        {
            var error = ApiErrorMapper.Map(new NullReferenceException("segredo interno"));

            error.Status.Should().Be(500);
            error.Code.Should().Be("internal_error");
            error.Message.Should().NotContain("segredo");
        }

        #endregion

        #region ApiErrorWriter

        private static async Task<(HttpContext ctx, string body)> Write(ApiError error, string? accept)
        {
            var ctx = new DefaultHttpContext();
            ctx.Response.Body = new MemoryStream();
            if (accept != null) ctx.Request.Headers.Accept = accept;

            await ApiErrorWriter.WriteAsync(ctx, error);

            ctx.Response.Body.Position = 0;
            var body = await new StreamReader(ctx.Response.Body).ReadToEndAsync();
            return (ctx, body);
        }

        [Fact]
        public async Task WriteAsync_ClienteLegado_RespondeTextoPuro()
        {
            var (ctx, body) = await Write(new ApiError(409, "business_rule", "Caixa fechado."), accept: null);

            ctx.Response.StatusCode.Should().Be(409);
            ctx.Response.ContentType.Should().StartWith("text/plain");
            body.Should().Be("Caixa fechado.");
        }

        [Fact]
        public async Task WriteAsync_ClienteAceitaProblemJson_RespondeProblemDetails()
        {
            var error = new ApiError(409, "category_in_use", "Categoria tem 3 produtos.", field: null)
                .With("productCount", 3);

            var (ctx, body) = await Write(error, accept: "application/problem+json");

            ctx.Response.StatusCode.Should().Be(409);
            ctx.Response.ContentType.Should().StartWith("application/problem+json");
            using var json = JsonDocument.Parse(body);
            json.RootElement.GetProperty("status").GetInt32().Should().Be(409);
            json.RootElement.GetProperty("detail").GetString().Should().Be("Categoria tem 3 produtos.");
            json.RootElement.GetProperty("code").GetString().Should().Be("category_in_use");
            json.RootElement.GetProperty("productCount").GetInt32().Should().Be(3);
        }

        #endregion

        #region ProblemDetailsResultFilter

        private static ResultExecutingContext FilterContext(IActionResult result, string? accept)
        {
            var http = new DefaultHttpContext();
            if (accept != null) http.Request.Headers.Accept = accept;
            var action = new ActionContext(http, new RouteData(), new ActionDescriptor());
            return new ResultExecutingContext(action, new List<IFilterMetadata>(), result, controller: new object());
        }

        [Fact]
        public void OnResultExecuting_ErroEmTextoComAcceptProblemJson_ConverteParaProblemDetails()
        {
            var ctx = FilterContext(new ConflictObjectResult("Já existe um caixa aberto."), "application/problem+json");

            new ProblemDetailsResultFilter().OnResultExecuting(ctx);

            var result = ctx.Result.Should().BeAssignableTo<ObjectResult>().Subject;
            var problem = result.Value.Should().BeOfType<ProblemDetails>().Subject;
            problem.Status.Should().Be(409);
            problem.Detail.Should().Be("Já existe um caixa aberto.");
            problem.Extensions["code"].Should().Be("business_rule");
            result.ContentTypes.Should().Contain("application/problem+json");
        }

        [Fact]
        public void OnResultExecuting_ListaDeMensagensDeValidacao_JuntaNoDetail()
        {
            var ctx = FilterContext(new BadRequestObjectResult(new[] { "O campo [Login] é obrigatório.", "O campo [Senha] é obrigatório." }),
                "application/problem+json");

            new ProblemDetailsResultFilter().OnResultExecuting(ctx);

            var problem = ctx.Result.Should().BeAssignableTo<ObjectResult>().Subject.Value.Should().BeOfType<ProblemDetails>().Subject;
            problem.Detail.Should().Be("O campo [Login] é obrigatório. O campo [Senha] é obrigatório.");
            problem.Extensions["errors"].Should().BeEquivalentTo(new[] { "O campo [Login] é obrigatório.", "O campo [Senha] é obrigatório." });
        }

        [Fact]
        public void OnResultExecuting_ClienteLegado_MantemTexto()
        {
            var original = new BadRequestObjectResult("Nome é obrigatório.");
            var ctx = FilterContext(original, accept: null);

            new ProblemDetailsResultFilter().OnResultExecuting(ctx);

            ctx.Result.Should().BeSameAs(original);
        }

        [Fact]
        public void OnResultExecuting_RespostaDeSucesso_NaoAltera()
        {
            var original = new OkObjectResult("ok");
            var ctx = FilterContext(original, "application/problem+json");

            new ProblemDetailsResultFilter().OnResultExecuting(ctx);

            ctx.Result.Should().BeSameAs(original);
        }

        [Fact]
        public void OnResultExecuting_StatusSemCorpo_ConverteParaProblemDetails()
        {
            var ctx = FilterContext(new NotFoundResult(), "application/problem+json");

            new ProblemDetailsResultFilter().OnResultExecuting(ctx);

            var problem = ctx.Result.Should().BeAssignableTo<ObjectResult>().Subject.Value.Should().BeOfType<ProblemDetails>().Subject;
            problem.Status.Should().Be(404);
            problem.Extensions["code"].Should().Be("not_found");
        }

        #endregion
    }
}
