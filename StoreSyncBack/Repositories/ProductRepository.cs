using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class ProductRepository : IProductRepository
    {
        private readonly IDbConnection _db;

        public ProductRepository(IDbConnection db)
        {
            _db = db;
        }

        public Task<PaginatedResult<Product>> GetAllProductsAsync(int limit = 50, int offset = 0)
            => SearchProductsAsync(new ProductFilter(), 0, limit, offset);

        private static readonly Dictionary<string, string> ProductSorts = new()
        {
            ["name"] = "p.name ASC",
            ["-name"] = "p.name DESC",
            ["price"] = "p.price ASC, p.name ASC",
            ["-price"] = "p.price DESC, p.name ASC",
            ["stock"] = "p.stock_quantity ASC, p.name ASC",
            ["-stock"] = "p.stock_quantity DESC, p.name ASC",
            ["recent"] = "p.created_at DESC, p.name ASC",
        };

        /// <summary>Busca e categoria (base das contagens dos chips).</summary>
        private static SqlFiltro FiltroBase(ProductFilter filter)
        {
            var f = new SqlFiltro().Busca(filter.Search, new[] { "p.name", "p.reference" });
            if (filter.CategoryId.HasValue) f.E("p.category_id = @CategoryId", "CategoryId", filter.CategoryId.Value);
            return f;
        }

        public async Task<PaginatedResult<Product>> SearchProductsAsync(ProductFilter filter, int limiteBaixo, int limit, int offset)
        {
            var f = FiltroBase(filter);
            if (filter.Estoque == EstoqueFiltro.Baixo)
                f.E("p.stock_quantity > 0").E("p.stock_quantity <= COALESCE(p.min_stock, @LimiteBaixo)", "LimiteBaixo", limiteBaixo);
            else if (filter.Estoque == EstoqueFiltro.Zerado)
                f.E("p.stock_quantity <= 0");

            var totalCount = await _db.ExecuteScalarAsync<int>($"SELECT COUNT(*) FROM product p {f.Where};", f.Params);

            f.Params.Add("Limit", limit);
            f.Params.Add("Offset", offset);
            var sql = $@"
                SELECT
                    p.product_id AS ProductId,
                    p.reference AS Reference,
                    p.name AS Name,
                    p.category_id AS CategoryId,
                    p.price AS Price,
                    p.cost_price AS CostPrice,
                    p.stock_quantity AS StockQuantity,
                    p.min_stock AS MinStock,
                    p.created_at AS CreatedAt,
                    TRUE AS _splitCategory,
                    c.category_id AS CategoryId,
                    c.name AS Name,
                    c.created_at AS CreatedAt
                FROM product p
                LEFT JOIN category c ON p.category_id = c.category_id
                {f.Where}
                ORDER BY {SqlFiltro.OrderBy(filter.Sort, ProductSorts, ProductSorts["name"])}
                LIMIT @Limit OFFSET @Offset;
            ";

            var result = await _db.QueryAsync<Product, Category, Product>(
                sql,
                (product, category) =>
                {
                    if (category != null && category.CategoryId != Guid.Empty)
                        product.Category = category;
                    return product;
                },
                f.Params,
                splitOn: "_splitCategory"
            );

            return new PaginatedResult<Product>
            {
                Items = result,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        public async Task<ProductSummary> GetProductSummaryAsync(ProductFilter filter, int limiteBaixo)
        {
            var f = FiltroBase(filter);
            f.Params.Add("LimiteBaixo", limiteBaixo);
            return await _db.QuerySingleAsync<ProductSummary>($@"
                SELECT
                    COUNT(*)::int AS Total,
                    COUNT(*) FILTER (WHERE p.stock_quantity > 0 AND p.stock_quantity <= COALESCE(p.min_stock, @LimiteBaixo))::int AS Baixo,
                    COUNT(*) FILTER (WHERE p.stock_quantity <= 0)::int AS Zerado
                FROM product p
                {f.Where};", f.Params);
        }

        public async Task<Product?> GetProductByIdAsync(Guid productId)
        {
            var sql = @"
                SELECT
                    p.product_id AS ProductId,
                    p.reference AS Reference,
                    p.name AS Name,
                    p.category_id AS CategoryId,
                    p.price AS Price,
                    p.cost_price AS CostPrice,
                    p.stock_quantity AS StockQuantity,
                    p.min_stock AS MinStock,
                    p.created_at AS CreatedAt,
                    TRUE AS _splitCategory,
                    c.category_id AS CategoryId,
                    c.name AS Name,
                    c.created_at AS CreatedAt
                FROM product p
                LEFT JOIN category c ON p.category_id = c.category_id
                WHERE p.product_id = @Id;
            ";

            var result = await _db.QueryAsync<Product, Category, Product>(
                sql,
                (product, category) =>
                {
                    if (category != null && category.CategoryId != Guid.Empty)
                        product.Category = category;
                    return product;
                },
                new { Id = productId },
                splitOn: "_splitCategory"
            );
            return result.FirstOrDefault();
        }

        public async Task<int> CreateProductAsync(Product product)
        {
            if (product.ProductId == Guid.Empty)
                product.ProductId = Guid.NewGuid();

            if (product.CreatedAt == default)
                product.CreatedAt = BrazilDateTime.Now;

            var sql = @"
                INSERT INTO product (product_id, reference, name, category_id, price, cost_price, stock_quantity, min_stock, created_at)
                VALUES (@ProductId, @Reference, @Name, @CategoryId, @Price, @CostPrice, @StockQuantity, @MinStock, @CreatedAt);
            ";

            var affected = await _db.ExecuteAsync(sql, new
            {
                product.ProductId,
                product.Reference,
                product.Name,
                CategoryId = product.CategoryId,
                product.Price,
                product.CostPrice,
                product.StockQuantity,
                product.MinStock,
                product.CreatedAt
            });

            return affected;
        }

        public async Task<int> UpdateProductAsync(Product product)
        {
            var sql = @"
                UPDATE product
                SET
                    reference = @Reference,
                    name = @Name,
                    category_id = @CategoryId,
                    price = @Price,
                    cost_price = @CostPrice,
                    min_stock = @MinStock
                WHERE product_id = @ProductId;
            ";

            var affected = await _db.ExecuteAsync(sql, new
            {
                product.Reference,
                product.Name,
                CategoryId = product.CategoryId,
                product.Price,
                product.CostPrice,
                product.MinStock,
                product.ProductId
            });

            return affected;
        }

        public async Task<int> DeleteProductAsync(Guid productId)
        {
            var sql = "DELETE FROM product WHERE product_id = @Id;";
            var affected = await _db.ExecuteAsync(sql, new { Id = productId });
            return affected;
        }

        // ── Etapa 4: duplicidade e estoque ──────────────────────────────

        public async Task<DuplicateCheck> FindDuplicateReferenceAsync(string reference, Guid? excludeId)
        {
            return await _db.QueryFirstOrDefaultAsync<DuplicateCheck>(@"
                SELECT TRUE AS ""Exists"", product_id AS Id, name AS Name, reference AS Reference
                FROM product
                WHERE lower(reference) = lower(@Valor)
                  AND (@ExcludeId::uuid IS NULL OR product_id <> @ExcludeId::uuid)
                LIMIT 1;", new { Valor = reference, ExcludeId = excludeId }) ?? DuplicateCheck.None;
        }

        public async Task<StockMovement?> ApplyStockMovementAsync(StockMovement movement, int? delta, int? novoTotal)
        {
            if (_db.State != ConnectionState.Open)
                _db.Open();

            using var transaction = _db.BeginTransaction();
            try
            {
                // Trava a linha: venda e ajuste ao mesmo tempo não se perdem.
                var atual = await _db.ExecuteScalarAsync<int?>(
                    "SELECT stock_quantity FROM product WHERE product_id = @Id FOR UPDATE;",
                    new { Id = movement.ProductId }, transaction)
                    ?? throw new KeyNotFoundException("Produto não encontrado.");

                var novo = novoTotal ?? atual + (delta ?? 0);
                if (novo < 0)
                {
                    transaction.Rollback();
                    return null;
                }

                await _db.ExecuteAsync(
                    "UPDATE product SET stock_quantity = @Novo WHERE product_id = @Id;",
                    new { Novo = novo, Id = movement.ProductId }, transaction);

                movement.StockBefore = atual;
                movement.StockAfter = novo;
                movement.Quantity = novo - atual;
                await InserirMovimentoAsync(_db, movement, transaction);

                transaction.Commit();
                return movement;
            }
            catch
            {
                if (transaction.Connection != null) transaction.Rollback();
                throw;
            }
        }

        public Task RecordStockMovementAsync(StockMovement movement) =>
            InserirMovimentoAsync(_db, movement, null);

        /// <summary>Também usado pelo SaleRepository dentro da transação de finalizar/cancelar.</summary>
        internal static Task InserirMovimentoAsync(IDbConnection db, StockMovement m, IDbTransaction? transaction) =>
            db.ExecuteAsync(@"
                INSERT INTO stock_movement
                    (movement_id, product_id, type, quantity, stock_before, stock_after, reason, note, sale_id, user_id, created_at)
                VALUES
                    (@MovementId, @ProductId, @Type, @Quantity, @StockBefore, @StockAfter, @Reason, @Note, @SaleId, @UserId, @CreatedAt);",
                new
                {
                    MovementId = m.MovementId == Guid.Empty ? Guid.NewGuid() : m.MovementId,
                    m.ProductId,
                    Type = (short)m.Type,
                    m.Quantity,
                    m.StockBefore,
                    m.StockAfter,
                    m.Reason,
                    m.Note,
                    m.SaleId,
                    m.UserId,
                    CreatedAt = m.CreatedAt == default ? BrazilDateTime.Now : m.CreatedAt
                }, transaction);

        public async Task<PaginatedResult<StockMovement>> GetStockMovementsAsync(Guid productId, int limit, int offset)
        {
            var totalCount = await _db.ExecuteScalarAsync<int>(
                "SELECT COUNT(*) FROM stock_movement WHERE product_id = @Id;", new { Id = productId });

            var items = await _db.QueryAsync<StockMovement>(@"
                SELECT
                    m.movement_id  AS MovementId,
                    m.product_id   AS ProductId,
                    m.type         AS Type,
                    m.quantity     AS Quantity,
                    m.stock_before AS StockBefore,
                    m.stock_after  AS StockAfter,
                    m.reason       AS Reason,
                    m.note         AS Note,
                    m.sale_id      AS SaleId,
                    s.referencia   AS SaleReference,
                    m.user_id      AS UserId,
                    u.login        AS UserLogin,
                    m.created_at   AS CreatedAt
                FROM stock_movement m
                LEFT JOIN sale s ON s.sale_id = m.sale_id
                LEFT JOIN ""user"" u ON u.user_id = m.user_id
                WHERE m.product_id = @Id
                ORDER BY m.created_at DESC
                LIMIT @Limit OFFSET @Offset;", new { Id = productId, Limit = limit, Offset = offset });

            return new PaginatedResult<StockMovement>
            {
                Items = items,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        public Task<ProductSalesSummary> GetSalesSummaryAsync(Guid productId, DateTime from) =>
            _db.QuerySingleAsync<ProductSalesSummary>($@"
                SELECT COALESCE(SUM(si.quantity), 0)::int AS Quantidade,
                       COALESCE(SUM(si.total_price), 0) AS Total
                FROM sale_item si
                JOIN sale s ON s.sale_id = si.sale_id
                WHERE si.product_id = @Id
                  AND s.status = {SaleStatus.Finalizada}
                  AND s.sale_date >= @From;", new { Id = productId, From = from.Date });
    }
}
