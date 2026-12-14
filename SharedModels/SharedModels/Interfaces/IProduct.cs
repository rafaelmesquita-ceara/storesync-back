namespace SharedModels.Interfaces;

public interface IProductRepository
{
    Task<DuplicateCheck> FindDuplicateReferenceAsync(string reference, Guid? excludeId);
    /// <summary>Aplica o movimento travando o produto: novoTotal (definir) ou delta. Null se o estoque ficaria negativo.</summary>
    Task<StockMovement?> ApplyStockMovementAsync(StockMovement movement, int? delta, int? novoTotal);
    Task RecordStockMovementAsync(StockMovement movement);
    Task<PaginatedResult<StockMovement>> GetStockMovementsAsync(Guid productId, int limit, int offset);
    Task<ProductSalesSummary> GetSalesSummaryAsync(Guid productId, DateTime from);
    Task<PaginatedResult<Product>> SearchProductsAsync(ProductFilter filter, int limiteBaixo, int limit, int offset);
    Task<ProductSummary> GetProductSummaryAsync(ProductFilter filter, int limiteBaixo);
    Task<PaginatedResult<Product>> GetAllProductsAsync(int limit = 50, int offset = 0);
    Task<Product?> GetProductByIdAsync(Guid productId);
    Task<int> CreateProductAsync(Product product);
    Task<int> UpdateProductAsync(Product product);
    Task<int> DeleteProductAsync(Guid productId);
}

public interface IProductService
{
    Task<PaginatedResult<Product>> GetAllProductsAsync(int limit = 50, int offset = 0);
    Task<Product?> GetProductByIdAsync(Guid productId);
    Task<int> CreateProductAsync(Product product);
    Task<int> UpdateProductAsync(Product product);
    Task<int> DeleteProductAsync(Guid productId);
}
