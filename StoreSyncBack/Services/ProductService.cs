using Microsoft.Extensions.Options;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    /// <summary>Seção "Estoque" do appsettings.</summary>
    public class EstoqueSettings
    {
        /// <summary>Padrão do estoque "baixo" (1 até este valor) enquanto o Dono não define outro em Configurações.</summary>
        public int LimiteBaixo { get; set; } = 3;
    }

    public class ProductService : IProductService, IProductQueryService, IProductStockService
    {
        private readonly IProductRepository _repo;
        private readonly int _limitePadrao;
        private readonly ISettingsService? _settings;

        public ProductService(IProductRepository repo, IOptions<EstoqueSettings>? estoque = null, ISettingsService? settings = null)
        {
            _repo = repo;
            _limitePadrao = Math.Max(0, estoque?.Value?.LimiteBaixo ?? 3);
            _settings = settings;
        }

        /// <summary>Limite global (Configurações); o produto com estoque mínimo próprio usa o dele.</summary>
        private async Task<int> LimiteBaixoAsync() =>
            _settings == null ? _limitePadrao : await _settings.GetLimiteBaixoAsync();

        public Task<PaginatedResult<Product>> GetAllProductsAsync(int limit = 50, int offset = 0)
        {
            return _repo.GetAllProductsAsync(limit, offset);
        }

        public async Task<PaginatedResult<Product>> SearchProductsAsync(ProductFilter filter, int limit = 50, int offset = 0)
        {
            NormalizarFiltro(filter);
            return await _repo.SearchProductsAsync(filter, await LimiteBaixoAsync(), limit, offset);
        }

        public async Task<ProductSummary> GetProductSummaryAsync(ProductFilter filter)
        {
            NormalizarFiltro(filter);
            var limite = await LimiteBaixoAsync();
            var resumo = await _repo.GetProductSummaryAsync(filter, limite);
            resumo.LimiteBaixo = limite;
            return resumo;
        }

        private static void NormalizarFiltro(ProductFilter filter)
        {
            filter.Search = FiltroValidacao.Busca(filter.Search);
            filter.Estoque = FiltroValidacao.Opcao(filter.Estoque, EstoqueFiltro.Todos, "estoque");
            filter.Sort = FiltroValidacao.Opcao(filter.Sort, ProductFilter.Sorts, "sort");
        }

        public Task<Product?> GetProductByIdAsync(Guid productId)
        {
            return _repo.GetProductByIdAsync(productId);
        }

        public async Task<int> CreateProductAsync(Product product)
        {
            if (product == null)
                throw new ArgumentNullException(nameof(product));

            ValidarCampos(product);
            product.Reference = Duplicidade.Texto(product.Reference);
            await GarantirCodigoUnicoAsync(product.Reference, null);

            if (product.ProductId == Guid.Empty)
                product.ProductId = Guid.NewGuid();

            if (product.CreatedAt == default)
                product.CreatedAt = BrazilDateTime.Now;

            var affected = await _repo.CreateProductAsync(product);

            if (affected > 0 && product.StockQuantity > 0)
            {
                await _repo.RecordStockMovementAsync(NovoMovimento(product.ProductId, StockMovementType.EstoqueInicial,
                    "Estoque inicial", null, null, quantidade: product.StockQuantity, antes: 0, depois: product.StockQuantity));
            }

            return affected;
        }

        /// <summary>
        /// Atualiza o cadastro. O estoque não é gravado aqui: se mudou (desktop), vira um movimento
        /// "Edição do cadastro" aplicado de forma atômica, e o histórico continua fechando.
        /// </summary>
        public async Task<int> UpdateProductAsync(Product product)
        {
            if (product == null)
                throw new ArgumentNullException(nameof(product));

            if (product.ProductId == Guid.Empty)
                throw new ArgumentException("ProductId inválido.", nameof(product.ProductId));

            ValidarCampos(product);
            product.Reference = Duplicidade.Texto(product.Reference);
            await GarantirCodigoUnicoAsync(product.Reference, product.ProductId);

            var atual = await _repo.GetProductByIdAsync(product.ProductId);
            if (atual == null)
                return 0;

            if (atual.StockQuantity != product.StockQuantity)
            {
                await _repo.ApplyStockMovementAsync(NovoMovimento(product.ProductId, StockMovementType.EdicaoCadastro,
                    "Edição do cadastro", null, null), null, product.StockQuantity);
            }

            return await _repo.UpdateProductAsync(product);
        }

        public Task<int> DeleteProductAsync(Guid productId)
        {
            if (productId == Guid.Empty)
                throw new ArgumentException("ProductId inválido.", nameof(productId));

            return _repo.DeleteProductAsync(productId);
        }

        public async Task<StockMovement> AdjustStockAsync(Guid productId, StockAdjustmentRequest request, Guid? userId)
        {
            var tipo = FiltroValidacao.Opcao(request?.Tipo, StockAdjustmentKind.Todos, "tipo")
                ?? throw new ArgumentException("Informe o tipo: entrada, saida ou definir.", "tipo");
            var quantidade = request!.Quantidade;

            if (tipo == StockAdjustmentKind.Definir)
            {
                if (quantidade < 0)
                    throw new ArgumentException("O estoque não pode ficar negativo.", "quantidade");
            }
            else if (quantidade <= 0)
            {
                throw new ArgumentException("A quantidade deve ser maior que zero.", "quantidade");
            }

            var motivo = Duplicidade.Texto(request.Motivo)
                ?? throw new ArgumentException("Informe o motivo do ajuste.", "motivo");
            if (motivo.Length > 100)
                throw new ArgumentException("O motivo pode ter até 100 caracteres.", "motivo");

            var observacao = Duplicidade.Texto(request.Observacao);
            if (observacao?.Length > 500)
                throw new ArgumentException("A observação pode ter até 500 caracteres.", "observacao");

            var produto = await _repo.GetProductByIdAsync(productId)
                ?? throw new KeyNotFoundException("Produto não encontrado.");
            var atual = produto.StockQuantity;

            var (tipoMovimento, delta, novoTotal, depois) = tipo switch
            {
                StockAdjustmentKind.Entrada => (StockMovementType.Entrada, (int?)quantidade, (int?)null, atual + quantidade),
                StockAdjustmentKind.Saida => (StockMovementType.Saida, -quantidade, null, atual - quantidade),
                _ => (StockMovementType.Definir, null, quantidade, quantidade)
            };

            if (tipo == StockAdjustmentKind.Definir && depois == atual)
                throw new ArgumentException($"O estoque já é {atual}.", "quantidade");

            if (depois < 0)
                throw EstoqueNegativo(atual);

            var movimento = await _repo.ApplyStockMovementAsync(
                NovoMovimento(productId, tipoMovimento, motivo, observacao, userId), delta, novoTotal);

            // Null: uma venda baixou o estoque entre a leitura e o ajuste.
            return movimento ?? throw EstoqueNegativo(atual);
        }

        public Task<PaginatedResult<StockMovement>> GetStockMovementsAsync(Guid productId, int limit = 50, int offset = 0)
            => _repo.GetStockMovementsAsync(productId, limit, offset);

        public async Task<ProductSalesSummary> GetSalesSummaryAsync(Guid productId, int dias = 30)
        {
            if (dias < 1 || dias > 365)
                throw new ArgumentException("Use de 1 a 365 dias.", "dias");

            _ = await _repo.GetProductByIdAsync(productId)
                ?? throw new KeyNotFoundException("Produto não encontrado.");

            var resumo = await _repo.GetSalesSummaryAsync(productId, BrazilDateTime.Now.Date.AddDays(-(dias - 1)));
            resumo.Dias = dias;
            return resumo;
        }

        private static void ValidarCampos(Product product)
        {
            if (string.IsNullOrWhiteSpace(product.Name))
                throw new ArgumentException("Name é obrigatório.", nameof(product.Name));

            if (product.Price < 0)
                throw new ArgumentException("Price não pode ser negativo.", nameof(product.Price));

            if (product.CostPrice < 0)
                throw new ArgumentException("CostPrice não pode ser negativo.", nameof(product.CostPrice));

            if (product.StockQuantity < 0)
                throw new ArgumentException("StockQuantity não pode ser negativo.", nameof(product.StockQuantity));

            if (product.MinStock < 0)
                throw new ArgumentException("O estoque mínimo não pode ser negativo.", "minStock");
        }

        private async Task GarantirCodigoUnicoAsync(string? reference, Guid? productId)
        {
            if (reference == null) return;

            var existente = await _repo.FindDuplicateReferenceAsync(reference, productId);
            if (existente is { Exists: true })
                Duplicidade.Garantir(existente, "reference", $"Este código já é do produto {existente.Name}.");
        }

        private static StockMovement NovoMovimento(Guid productId, int tipo, string motivo, string? observacao, Guid? userId,
            int quantidade = 0, int? antes = null, int? depois = null) => new()
        {
            MovementId = Guid.NewGuid(),
            ProductId = productId,
            Type = tipo,
            Quantity = quantidade,
            StockBefore = antes,
            StockAfter = depois,
            Reason = motivo,
            Note = observacao,
            UserId = userId,
            CreatedAt = BrazilDateTime.Now
        };

        private static BusinessException EstoqueNegativo(int disponivel) =>
            new BusinessException("negative_stock", $"O estoque não pode ficar negativo: há {disponivel} em estoque.", field: "quantidade")
                .With("available", disponivel);
    }
}
