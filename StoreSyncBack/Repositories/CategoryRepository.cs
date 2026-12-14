using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class CategoryRepository : ICategoryRepository
    {
        private readonly IDbConnection _db;

        public CategoryRepository(IDbConnection db)
        {
            _db = db;
        }

        public Task<PaginatedResult<Category>> GetAllCategoriesAsync(int limit = 50, int offset = 0)
            => SearchCategoriesAsync(new CategoryFilter(), limit, offset);

        public async Task<PaginatedResult<Category>> SearchCategoriesAsync(CategoryFilter filter, int limit, int offset)
        {
            var f = new SqlFiltro().Busca(filter.Search, new[] { "c.name" });
            var totalCount = await _db.ExecuteScalarAsync<int>($"SELECT COUNT(*) FROM category c {f.Where};", f.Params);

            f.Params.Add("Limit", limit);
            f.Params.Add("Offset", offset);
            var result = await _db.QueryAsync<Category>($@"
                SELECT c.category_id AS CategoryId, c.name AS Name, c.created_at AS CreatedAt,
                       (SELECT COUNT(*) FROM product p WHERE p.category_id = c.category_id)::int AS ProductCount
                FROM category c
                {f.Where}
                ORDER BY c.name
                LIMIT @Limit OFFSET @Offset;", f.Params);

            return new PaginatedResult<Category>
            {
                Items = result,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        public async Task<Category?> GetCategoryByIdAsync(Guid categoryId)
        {
            var sql = @"SELECT category_id AS CategoryId, name AS Name, created_at AS CreatedAt
                        FROM category
                        WHERE category_id = @Id;";
            return await _db.QueryFirstOrDefaultAsync<Category?>(sql, new { Id = categoryId });
        }

        public async Task<int> CreateCategoryAsync(Category category)
        {
            if (category.CategoryId == Guid.Empty)
                category.CategoryId = Guid.NewGuid();

            if (category.CreatedAt == default)
                category.CreatedAt = BrazilDateTime.Now;

            var sql = @"
                INSERT INTO category (category_id, name, created_at)
                VALUES (@CategoryId, @Name, @CreatedAt);";

            var affected = await _db.ExecuteAsync(sql, category);
            return affected; // normalmente 1 se inserido
        }

        public async Task<int> UpdateCategoryAsync(Category category)
        {
            var sql = @"
                UPDATE category
                SET name = @Name
                WHERE category_id = @CategoryId;";
            var affected = await _db.ExecuteAsync(sql, new { category.Name, category.CategoryId });
            return affected; // linhas afetadas (0 se não existia)
        }

        public async Task<int> DeleteCategoryAsync(Guid categoryId)
        {
            var sql = "DELETE FROM category WHERE category_id = @Id;";
            var affected = await _db.ExecuteAsync(sql, new { Id = categoryId });
            return affected;
        }

        public async Task<int> CountProductsByCategoryAsync(Guid categoryId)
        {
            var sql = "SELECT COUNT(*) FROM product WHERE category_id = @Id;";
            return await _db.ExecuteScalarAsync<int>(sql, new { Id = categoryId });
        }

        public async Task<DuplicateCheck> FindDuplicateNameAsync(string name, Guid? excludeId)
        {
            return await _db.QueryFirstOrDefaultAsync<DuplicateCheck>(@"
                SELECT TRUE AS ""Exists"", category_id AS Id, name AS Name
                FROM category
                WHERE lower(trim(name)) = lower(trim(@Valor))
                  AND (@ExcludeId::uuid IS NULL OR category_id <> @ExcludeId::uuid)
                LIMIT 1;", new { Valor = name, ExcludeId = excludeId }) ?? DuplicateCheck.None;
        }
    }
}
