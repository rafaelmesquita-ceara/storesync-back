using FluentAssertions;
using FluentValidation;
using Microsoft.Extensions.Options;
using Moq;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;
using StoreSyncBack.Services;
using StoreSyncBack.Tests.Fixtures;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Services
{
    /// <summary>Etapa 4 do mobile: estoque com histórico, duplicidades com link, exclusão de funcionário, resumo do cliente.</summary>
    public class CadastrosServiceTests
    {
        private static DuplicateCheck Existe(string name, string? reference = null) =>
            new() { Exists = true, Id = Guid.NewGuid(), Name = name, Reference = reference };

        #region Produto: duplicidade

        private readonly Mock<IProductRepository> _productRepo = new();
        private ProductService Produtos() => new(_productRepo.Object);

        [Fact]
        public async Task CreateProductAsync_CodigoJaExiste_LancaDuplicateComLinkParaOExistente()
        {
            var existente = Existe("Camiseta básica M", "7891000123456");
            _productRepo.Setup(r => r.FindDuplicateReferenceAsync("7891000123456", It.IsAny<Guid?>())).ReturnsAsync(existente);
            var produto = TestData.CreateProduct();
            produto.Reference = " 7891000123456 ";

            var act = () => Produtos().CreateProductAsync(produto);

            var ex = (await act.Should().ThrowAsync<BusinessException>()).Which;
            ex.Code.Should().Be("duplicate");
            ex.Field.Should().Be("reference");
            ex.Message.Should().Contain("Camiseta básica M");
            ex.Extensions["conflictId"].Should().Be(existente.Id);
            _productRepo.Verify(r => r.CreateProductAsync(It.IsAny<Product>()), Times.Never);
        }

        [Fact]
        public async Task UpdateProductAsync_CodigoDeOutroProduto_LancaDuplicateExcluindoOProprio()
        {
            var produto = TestData.CreateProduct();
            _productRepo.Setup(r => r.FindDuplicateReferenceAsync(produto.Reference!, produto.ProductId)).ReturnsAsync(Existe("Outro"));

            var act = () => Produtos().UpdateProductAsync(produto);

            (await act.Should().ThrowAsync<BusinessException>()).Which.Code.Should().Be("duplicate");
        }

        #endregion

        #region Produto: estoque inicial e edição registram movimento

        [Fact]
        public async Task CreateProductAsync_ComEstoqueInicial_RegistraMovimentoEstoqueInicial()
        {
            _productRepo.Setup(r => r.FindDuplicateReferenceAsync(It.IsAny<string>(), It.IsAny<Guid?>())).ReturnsAsync(DuplicateCheck.None);
            _productRepo.Setup(r => r.CreateProductAsync(It.IsAny<Product>())).ReturnsAsync(1);
            var produto = TestData.CreateProduct(stock: 12);

            await Produtos().CreateProductAsync(produto);

            _productRepo.Verify(r => r.RecordStockMovementAsync(It.Is<StockMovement>(m =>
                m.ProductId == produto.ProductId && m.Type == StockMovementType.EstoqueInicial &&
                m.Quantity == 12 && m.StockBefore == 0 && m.StockAfter == 12)), Times.Once);
        }

        [Fact]
        public async Task CreateProductAsync_SemEstoque_NaoRegistraMovimento()
        {
            _productRepo.Setup(r => r.CreateProductAsync(It.IsAny<Product>())).ReturnsAsync(1);

            await Produtos().CreateProductAsync(TestData.CreateProduct(stock: 0));

            _productRepo.Verify(r => r.RecordStockMovementAsync(It.IsAny<StockMovement>()), Times.Never);
        }

        [Fact]
        public async Task UpdateProductAsync_EstoqueAlterado_AplicaMovimentoDeEdicaoAntesDeSalvar()
        {
            var atual = TestData.CreateProduct(stock: 10);
            var editado = TestData.CreateProduct(stock: 7);
            editado.ProductId = atual.ProductId;
            _productRepo.Setup(r => r.GetProductByIdAsync(atual.ProductId)).ReturnsAsync(atual);
            _productRepo.Setup(r => r.ApplyStockMovementAsync(It.IsAny<StockMovement>(), null, 7)).ReturnsAsync(new StockMovement());
            _productRepo.Setup(r => r.UpdateProductAsync(editado)).ReturnsAsync(1);

            var result = await Produtos().UpdateProductAsync(editado);

            result.Should().Be(1);
            _productRepo.Verify(r => r.ApplyStockMovementAsync(It.Is<StockMovement>(m =>
                m.Type == StockMovementType.EdicaoCadastro && m.ProductId == atual.ProductId), null, 7), Times.Once);
        }

        [Fact]
        public async Task UpdateProductAsync_EstoqueIgual_NaoGeraMovimento()
        {
            var atual = TestData.CreateProduct(stock: 10);
            _productRepo.Setup(r => r.GetProductByIdAsync(atual.ProductId)).ReturnsAsync(atual);
            _productRepo.Setup(r => r.UpdateProductAsync(It.IsAny<Product>())).ReturnsAsync(1);

            await Produtos().UpdateProductAsync(atual);

            _productRepo.Verify(r => r.ApplyStockMovementAsync(It.IsAny<StockMovement>(), It.IsAny<int?>(), It.IsAny<int?>()), Times.Never);
        }

        [Fact]
        public async Task UpdateProductAsync_ProdutoInexistente_RetornaZeroSemGravar()
        {
            var produto = TestData.CreateProduct();
            _productRepo.Setup(r => r.GetProductByIdAsync(produto.ProductId)).ReturnsAsync((Product?)null);

            var result = await Produtos().UpdateProductAsync(produto);

            result.Should().Be(0);
            _productRepo.Verify(r => r.UpdateProductAsync(It.IsAny<Product>()), Times.Never);
        }

        #endregion

        #region Produto: ajuste rápido de estoque

        private Product ArrangeProduto(int estoque)
        {
            var produto = TestData.CreateProduct(stock: estoque);
            _productRepo.Setup(r => r.GetProductByIdAsync(produto.ProductId)).ReturnsAsync(produto);
            _productRepo.Setup(r => r.ApplyStockMovementAsync(It.IsAny<StockMovement>(), It.IsAny<int?>(), It.IsAny<int?>()))
                .ReturnsAsync((StockMovement m, int? _, int? _) => m);
            return produto;
        }

        [Theory]
        [InlineData("entrada", 10, 10, null)]
        [InlineData("Saida", 3, -3, null)]
        public async Task AdjustStockAsync_EntradaOuSaida_AplicaDeltaComSinal(string tipo, int qtd, int delta, int? total)
        {
            var produto = ArrangeProduto(12);
            var userId = Guid.NewGuid();

            await Produtos().AdjustStockAsync(produto.ProductId, new StockAdjustmentRequest { Tipo = tipo, Quantidade = qtd, Motivo = " Compra " }, userId);

            _productRepo.Verify(r => r.ApplyStockMovementAsync(It.Is<StockMovement>(m =>
                m.Reason == "Compra" && m.UserId == userId && m.ProductId == produto.ProductId &&
                m.Type == (delta > 0 ? StockMovementType.Entrada : StockMovementType.Saida)), delta, total), Times.Once);
        }

        [Fact]
        public async Task AdjustStockAsync_Definir_AplicaNovoTotal()
        {
            var produto = ArrangeProduto(12);

            await Produtos().AdjustStockAsync(produto.ProductId, new StockAdjustmentRequest { Tipo = "definir", Quantidade = 11, Motivo = "Contagem" }, null);

            _productRepo.Verify(r => r.ApplyStockMovementAsync(It.Is<StockMovement>(m => m.Type == StockMovementType.Definir), null, 11), Times.Once);
        }

        [Fact]
        public async Task AdjustStockAsync_SaidaMaiorQueEstoque_LancaNegativeStockSemAplicar()
        {
            var produto = ArrangeProduto(2);

            var act = () => Produtos().AdjustStockAsync(produto.ProductId, new StockAdjustmentRequest { Tipo = "saida", Quantidade = 5, Motivo = "Perda" }, null);

            var ex = (await act.Should().ThrowAsync<BusinessException>()).Which;
            ex.Code.Should().Be("negative_stock");
            ex.Field.Should().Be("quantidade");
            ex.Extensions["available"].Should().Be(2);
            _productRepo.Verify(r => r.ApplyStockMovementAsync(It.IsAny<StockMovement>(), It.IsAny<int?>(), It.IsAny<int?>()), Times.Never);
        }

        [Fact]
        public async Task AdjustStockAsync_EstoqueMudouNoMeioERepositorioRecusa_LancaNegativeStock()
        {
            var produto = ArrangeProduto(5);
            _productRepo.Setup(r => r.ApplyStockMovementAsync(It.IsAny<StockMovement>(), It.IsAny<int?>(), It.IsAny<int?>()))
                .ReturnsAsync((StockMovement?)null);

            var act = () => Produtos().AdjustStockAsync(produto.ProductId, new StockAdjustmentRequest { Tipo = "saida", Quantidade = 5, Motivo = "Perda" }, null);

            (await act.Should().ThrowAsync<BusinessException>()).Which.Code.Should().Be("negative_stock");
        }

        [Theory]
        [InlineData("doar", 1, "Outro", "tipo")]
        [InlineData(null, 1, "Outro", "tipo")]
        [InlineData("entrada", 0, "Compra", "quantidade")]
        [InlineData("saida", -2, "Perda", "quantidade")]
        [InlineData("definir", -1, "Contagem", "quantidade")]
        [InlineData("definir", 12, "Contagem", "quantidade")]
        [InlineData("entrada", 1, "  ", "motivo")]
        public async Task AdjustStockAsync_PedidoInvalido_LancaArgumentExceptionNoCampo(string? tipo, int qtd, string motivo, string campo)
        {
            var produto = ArrangeProduto(12);

            var act = () => Produtos().AdjustStockAsync(produto.ProductId, new StockAdjustmentRequest { Tipo = tipo, Quantidade = qtd, Motivo = motivo }, null);

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be(campo);
        }

        [Fact]
        public async Task AdjustStockAsync_MotivoLongo_LancaArgumentException()
        {
            var produto = ArrangeProduto(12);

            var act = () => Produtos().AdjustStockAsync(produto.ProductId, new StockAdjustmentRequest { Tipo = "entrada", Quantidade = 1, Motivo = new string('x', 101) }, null);

            (await act.Should().ThrowAsync<ArgumentException>()).Which.ParamName.Should().Be("motivo");
        }

        [Fact]
        public async Task AdjustStockAsync_ProdutoInexistente_LancaKeyNotFound()
        {
            var act = () => Produtos().AdjustStockAsync(Guid.NewGuid(), new StockAdjustmentRequest { Tipo = "entrada", Quantidade = 1, Motivo = "Compra" }, null);

            await act.Should().ThrowAsync<KeyNotFoundException>();
        }

        [Fact]
        public async Task GetSalesSummaryAsync_30Dias_ConsultaAPartirDe29DiasAtras()
        {
            var produto = ArrangeProduto(1);
            _productRepo.Setup(r => r.GetSalesSummaryAsync(produto.ProductId, It.IsAny<DateTime>())).ReturnsAsync(new ProductSalesSummary { Quantidade = 34 });

            var result = await Produtos().GetSalesSummaryAsync(produto.ProductId);

            result.Quantidade.Should().Be(34);
            result.Dias.Should().Be(30);
            _productRepo.Verify(r => r.GetSalesSummaryAsync(produto.ProductId, BrazilDateTime.Now.Date.AddDays(-29)), Times.Once);
        }

        [Fact]
        public async Task GetSalesSummaryAsync_ProdutoInexistente_LancaKeyNotFound()
        {
            var act = () => Produtos().GetSalesSummaryAsync(Guid.NewGuid());

            await act.Should().ThrowAsync<KeyNotFoundException>();
        }

        #endregion

        #region Categoria, cliente, funcionário: duplicidade

        [Fact]
        public async Task CreateCategoryAsync_NomeJaExisteSemDiferenciarMaiusculas_LancaDuplicate()
        {
            var repo = new Mock<ICategoryRepository>();
            var existente = Existe("Vestuário");
            repo.Setup(r => r.FindDuplicateNameAsync("vestuário", null)).ReturnsAsync(existente);

            var act = () => new CategoryService(repo.Object).CreateCategoryAsync(new Category { Name = "  vestuário " });

            var ex = (await act.Should().ThrowAsync<BusinessException>()).Which;
            ex.Code.Should().Be("duplicate");
            ex.Field.Should().Be("name");
            ex.Extensions["conflictId"].Should().Be(existente.Id);
        }

        [Fact]
        public async Task CreateClientAsync_CpfJaExiste_LancaDuplicateComNomeECodigo()
        {
            var repo = new Mock<IClientRepository>();
            repo.Setup(r => r.FindDuplicateDocumentAsync("12345678900", null)).ReturnsAsync(Existe("Ana Souza", "CLI00012"));
            var cliente = TestData.CreateClient();
            cliente.ClientId = Guid.Empty;
            cliente.CpfCnpj = "123.456.789-00";

            var act = () => new ClientService(repo.Object).CreateClientAsync(cliente);

            var ex = (await act.Should().ThrowAsync<BusinessException>()).Which;
            ex.Field.Should().Be("cpfCnpj");
            ex.Message.Should().Be("Este CPF já é de Ana Souza · CLI00012.");
        }

        [Fact]
        public async Task UpdateClientAsync_EmailDeOutroCliente_LancaDuplicateNoCampoEmail()
        {
            var repo = new Mock<IClientRepository>();
            var cliente = TestData.CreateClient();
            cliente.CpfCnpj = null;
            cliente.Email = " Ana@Loja.com ";
            repo.Setup(r => r.FindDuplicateEmailAsync("ana@loja.com", cliente.ClientId)).ReturnsAsync(Existe("Ana Souza", "CLI00012"));

            var act = () => new ClientService(repo.Object).UpdateClientAsync(cliente);

            (await act.Should().ThrowAsync<BusinessException>()).Which.Field.Should().Be("email");
        }

        [Fact]
        public async Task CreateClientAsync_SemDuplicidade_Grava()
        {
            var repo = new Mock<IClientRepository>();
            repo.Setup(r => r.FindDuplicateDocumentAsync(It.IsAny<string>(), It.IsAny<Guid?>())).ReturnsAsync(DuplicateCheck.None);
            repo.Setup(r => r.FindDuplicateEmailAsync(It.IsAny<string>(), It.IsAny<Guid?>())).ReturnsAsync(DuplicateCheck.None);
            repo.Setup(r => r.CreateClientAsync(It.IsAny<Client>())).ReturnsAsync(1);

            var result = await new ClientService(repo.Object).CreateClientAsync(TestData.CreateClient());

            result.Should().Be(1);
        }

        [Fact]
        public async Task CreateEmployeeAsync_CpfJaExiste_LancaDuplicate()
        {
            var repo = new Mock<IEmployeeRepository>();
            repo.Setup(r => r.FindDuplicateCpfAsync("12345678900", null)).ReturnsAsync(Existe("Júlia Martins"));
            var func = TestData.CreateEmployee();
            func.EmployeeId = Guid.Empty;
            func.Cpf = "123.456.789-00";

            var act = () => new EmployeeService(repo.Object).CreateEmployeeAsync(func);

            var ex = (await act.Should().ThrowAsync<BusinessException>()).Which;
            ex.Field.Should().Be("cpf");
            ex.Message.Should().Contain("Júlia Martins");
        }

        #endregion

        #region Funcionário: exclusão com vendas

        [Fact]
        public async Task DeleteEmployeeAsync_ComVendas_LancaEmployeeHasSalesComContagemEUsuario()
        {
            var repo = new Mock<IEmployeeRepository>();
            var func = TestData.CreateEmployee();
            var userId = Guid.NewGuid();
            repo.Setup(r => r.GetEmployeeByIdAsync(func.EmployeeId)).ReturnsAsync(func);
            repo.Setup(r => r.GetDependenciesAsync(func.EmployeeId))
                .ReturnsAsync(new EmployeeDependencies { SalesCount = 214, UserId = userId, UserLogin = "julia" });

            var act = () => new EmployeeService(repo.Object).DeleteEmployeeAsync(func.EmployeeId);

            var ex = (await act.Should().ThrowAsync<BusinessException>()).Which;
            ex.Code.Should().Be("employee_has_sales");
            ex.Message.Should().Contain("214 vendas");
            ex.Extensions["salesCount"].Should().Be(214);
            ex.Extensions["userId"].Should().Be(userId);
            repo.Verify(r => r.DeleteEmployeeAsync(It.IsAny<Guid>()), Times.Never);
        }

        [Fact]
        public async Task DeleteEmployeeAsync_ComComissoes_LancaEmployeeHasCommissions()
        {
            var repo = new Mock<IEmployeeRepository>();
            var func = TestData.CreateEmployee();
            repo.Setup(r => r.GetEmployeeByIdAsync(func.EmployeeId)).ReturnsAsync(func);
            repo.Setup(r => r.GetDependenciesAsync(func.EmployeeId)).ReturnsAsync(new EmployeeDependencies { CommissionsCount = 3 });

            var act = () => new EmployeeService(repo.Object).DeleteEmployeeAsync(func.EmployeeId);

            (await act.Should().ThrowAsync<BusinessException>()).Which.Code.Should().Be("employee_has_commissions");
        }

        [Fact]
        public async Task DeleteEmployeeAsync_SemDependencias_Exclui()
        {
            var repo = new Mock<IEmployeeRepository>();
            var func = TestData.CreateEmployee();
            repo.Setup(r => r.GetEmployeeByIdAsync(func.EmployeeId)).ReturnsAsync(func);
            repo.Setup(r => r.GetDependenciesAsync(func.EmployeeId)).ReturnsAsync(new EmployeeDependencies());
            repo.Setup(r => r.DeleteEmployeeAsync(func.EmployeeId)).ReturnsAsync(1);

            var result = await new EmployeeService(repo.Object).DeleteEmployeeAsync(func.EmployeeId);

            result.Should().Be(1);
        }

        #endregion

        #region Cliente: resumo

        [Fact]
        public async Task GetClientSummaryAsync_ClienteExiste_RetornaResumoComAReceber()
        {
            var repo = new Mock<IClientRepository>();
            var cliente = TestData.CreateClient();
            repo.Setup(r => r.GetClientByIdAsync(cliente.ClientId)).ReturnsAsync(cliente);
            repo.Setup(r => r.GetPurchaseSummaryAsync(cliente.ClientId)).ReturnsAsync(new ClientSummary { TotalComprado = 2340.5m, Compras = 11, AReceber = 180m });

            var result = await new ClientService(repo.Object).GetClientSummaryAsync(cliente.ClientId);

            result.Compras.Should().Be(11);
            result.TicketMedio.Should().Be(212.77m);
            result.AReceber.Should().Be(180m); // contas a receber em aberto do cliente (decisão K6)
        }

        [Fact]
        public async Task GetClientSummaryAsync_ClienteInexistente_LancaKeyNotFound()
        {
            var act = () => new ClientService(new Mock<IClientRepository>().Object).GetClientSummaryAsync(Guid.NewGuid());

            await act.Should().ThrowAsync<KeyNotFoundException>();
        }

        #endregion

        #region Usuário: login duplicado

        private static UserService Usuarios(Mock<IUserRepository> repo) => new(
            repo.Object, new Mock<IEmployeeRepository>().Object, new Mock<IRefreshTokenRepository>().Object,
            Options.Create(new JwtSettings { Key = "esta-e-uma-chave-super-secreta-32-chars", Issuer = "i", Audience = "a" }),
            new Mock<IValidator<UserLoginDto>>().Object, new Mock<IValidator<UserChangePasswordDto>>().Object,
            PerfisValidos().Object, new Mock<IAccessCache>().Object);

        private static Mock<IAccessRepository> PerfisValidos()
        {
            var access = new Mock<IAccessRepository>();
            access.Setup(r => r.GetProfileAsync(It.IsAny<string>())).ReturnsAsync((string id) => new AccessProfile { ProfileId = id, Name = id });
            access.Setup(r => r.FindUserByEmployeeAsync(It.IsAny<Guid>(), It.IsAny<Guid?>())).ReturnsAsync(DuplicateCheck.None);
            return access;
        }

        [Fact]
        public async Task CreateUserAsync_LoginJaExiste_LancaDuplicateNoCampoLogin()
        {
            var repo = new Mock<IUserRepository>();
            repo.Setup(r => r.FindDuplicateLoginAsync("julia", null)).ReturnsAsync(Existe("julia"));

            var act = () => Usuarios(repo).CreateUserAsync(new User { Login = " Julia ", Password = "segredo123", EmployeeId = Guid.NewGuid() });

            var ex = (await act.Should().ThrowAsync<BusinessException>()).Which;
            ex.Code.Should().Be("duplicate");
            ex.Field.Should().Be("login");
            repo.Verify(r => r.CreateUserAsync(It.IsAny<User>()), Times.Never);
        }

        #endregion

        #region "Já existe?" dos formulários

        [Fact]
        public async Task DuplicateCheck_ClienteDocumentoComMascara_ConsultaSoDigitos()
        {
            var clientRepo = new Mock<IClientRepository>();
            clientRepo.Setup(r => r.FindDuplicateDocumentAsync("12345678000190", null)).ReturnsAsync(Existe("Loja Parceira"));
            var service = new DuplicateCheckService(new Mock<IProductRepository>().Object, new Mock<ICategoryRepository>().Object,
                clientRepo.Object, new Mock<IEmployeeRepository>().Object, new Mock<IUserRepository>().Object);

            var result = await service.CheckClientDocumentAsync("12.345.678/0001-90", null);

            result.Exists.Should().BeTrue();
        }

        [Theory]
        [InlineData(null)]
        [InlineData("  ")]
        public async Task DuplicateCheck_ValorVazio_RetornaNaoExisteSemConsultar(string? valor)
        {
            var productRepo = new Mock<IProductRepository>(MockBehavior.Strict);
            var service = new DuplicateCheckService(productRepo.Object, new Mock<ICategoryRepository>().Object,
                new Mock<IClientRepository>().Object, new Mock<IEmployeeRepository>().Object, new Mock<IUserRepository>().Object);

            var result = await service.CheckProductReferenceAsync(valor, null);

            result.Exists.Should().BeFalse();
        }

        #endregion
    }
}
