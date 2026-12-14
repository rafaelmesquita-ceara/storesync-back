using Microsoft.Extensions.Options;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Services
{
    /// <summary>Seção "Estoque" do appsettings.</summary>
    public class EstoqueSettings
    {
        /// <summary>Estoque "baixo" = de 1 até este valor. Padrão 3 (decisão pendente: global × por produto).</summary>
        public int LimiteBaixo { get; set; } = 3;
    }

    public class ProductService : IProductService, IProductQueryService
    {
        private readonly IProductRepository _repo;
        private readonly int _limiteBaixo;

        public ProductService(IProductRepository repo, IOptions<EstoqueSettings>? estoque = null)
        {
            _repo = repo;
            _limiteBaixo = Math.Max(0, estoque?.Value?.LimiteBaixo ?? 3);
        }

        public Task<PaginatedResult<Product>> GetAllProductsAsync(int limit = 50, int offset = 0)
        {
            return _repo.GetAllProductsAsync(limit, offset);
        }

        public Task<PaginatedResult<Product>> SearchProductsAsync(ProductFilter filter, int limit = 50, int offset = 0)
        {
            NormalizarFiltro(filter);
            return _repo.SearchProductsAsync(filter, _limiteBaixo, limit, offset);
        }

        public async Task<ProductSummary> GetProductSummaryAsync(ProductFilter filter)
        {
            NormalizarFiltro(filter);
            var resumo = await _repo.GetProductSummaryAsync(filter, _limiteBaixo);
            resumo.LimiteBaixo = _limiteBaixo;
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

            if (string.IsNullOrWhiteSpace(product.Name))
                throw new ArgumentException("Name é obrigatório.", nameof(product.Name));

            if (product.Price < 0)
                throw new ArgumentException("Price não pode ser negativo.", nameof(product.Price));

            if (product.CostPrice < 0)
                throw new ArgumentException("CostPrice não pode ser negativo.", nameof(product.CostPrice));

            if (product.StockQuantity < 0)
                throw new ArgumentException("StockQuantity não pode ser negativo.", nameof(product.StockQuantity));

            if (product.ProductId == Guid.Empty)
                product.ProductId = Guid.NewGuid();

            if (product.CreatedAt == default)
                product.CreatedAt = BrazilDateTime.Now;

            return await _repo.CreateProductAsync(product);
        }

        public async Task<int> UpdateProductAsync(Product product)
        {
            if (product == null)
                throw new ArgumentNullException(nameof(product));

            if (product.ProductId == Guid.Empty)
                throw new ArgumentException("ProductId inválido.", nameof(product.ProductId));

            if (string.IsNullOrWhiteSpace(product.Name))
                throw new ArgumentException("Name é obrigatório.", nameof(product.Name));

            if (product.Price < 0)
                throw new ArgumentException("Price não pode ser negativo.", nameof(product.Price));

            if (product.CostPrice < 0)
                throw new ArgumentException("CostPrice não pode ser negativo.", nameof(product.CostPrice));

            if (product.StockQuantity < 0)
                throw new ArgumentException("StockQuantity não pode ser negativo.", nameof(product.StockQuantity));

            return await _repo.UpdateProductAsync(product);
        }

        public Task<int> DeleteProductAsync(Guid productId)
        {
            if (productId == Guid.Empty)
                throw new ArgumentException("ProductId inválido.", nameof(productId));

            return _repo.DeleteProductAsync(productId);
        }
    }
}
