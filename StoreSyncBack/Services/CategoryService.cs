using Npgsql;
using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    public class CategoryService : ICategoryService, ICategoryQueryService
    {
        private readonly ICategoryRepository _repo;

        public CategoryService(ICategoryRepository repo)
        {
            _repo = repo;
        }

        public Task<PaginatedResult<Category>> GetAllCategoriesAsync(int limit = 50, int offset = 0)
        {
            return _repo.GetAllCategoriesAsync(limit, offset);
        }

        public Task<PaginatedResult<Category>> SearchCategoriesAsync(CategoryFilter filter, int limit = 50, int offset = 0)
        {
            filter.Search = FiltroValidacao.Busca(filter.Search);
            return _repo.SearchCategoriesAsync(filter, limit, offset);
        }

        public Task<Category?> GetCategoryByIdAsync(Guid categoryId)
        {
            return _repo.GetCategoryByIdAsync(categoryId);
        }

        public async Task<int> CreateCategoryAsync(Category category)
        {
            // validações simples
            if (category == null)
                throw new ArgumentNullException(nameof(category));

            if (string.IsNullOrWhiteSpace(category.Name))
                throw new ArgumentException("Name é obrigatório", nameof(category.Name));

            category.Name = category.Name.Trim();
            await GarantirNomeUnicoAsync(category.Name, null);

            // Força CreatedAt
            if (category.CreatedAt == default)
                category.CreatedAt = BrazilDateTime.Now;

            try
            {
                return await _repo.CreateCategoryAsync(category);
            }
            catch (PostgresException ex) when (ex.SqlState == "23505")
            {
                throw new InvalidOperationException($"Já existe uma categoria com o nome '{category.Name}'.");
            }
        }

        public async Task<int> UpdateCategoryAsync(Category category)
        {
            if (category == null)
                throw new ArgumentNullException(nameof(category));

            if (category.CategoryId == Guid.Empty)
                throw new ArgumentException("CategoryId inválido", nameof(category.CategoryId));

            if (string.IsNullOrWhiteSpace(category.Name))
                throw new ArgumentException("Name é obrigatório", nameof(category.Name));

            category.Name = category.Name.Trim();
            await GarantirNomeUnicoAsync(category.Name, category.CategoryId);

            try
            {
                return await _repo.UpdateCategoryAsync(category);
            }
            catch (PostgresException ex) when (ex.SqlState == "23505")
            {
                throw new InvalidOperationException($"Já existe uma categoria com o nome '{category.Name}'.");
            }
        }

        private async Task GarantirNomeUnicoAsync(string nome, Guid? categoryId)
        {
            var existente = await _repo.FindDuplicateNameAsync(nome.ToLowerInvariant(), categoryId);
            if (existente is { Exists: true })
                Duplicidade.Garantir(existente, "name", $"Já existe a categoria \u201c{existente.Name}\u201d. Os nomes são únicos.");
        }

        public async Task<int> DeleteCategoryAsync(Guid categoryId)
        {
            if (categoryId == Guid.Empty)
                throw new ArgumentException("CategoryId inválido", nameof(categoryId));

            // A FK é ON DELETE SET NULL: sem esta checagem, excluir a categoria deixaria os produtos sem categoria.
            var produtos = await _repo.CountProductsByCategoryAsync(categoryId);
            if (produtos > 0)
            {
                var texto = produtos == 1 ? "1 produto vinculado" : $"{produtos} produtos vinculados";
                throw new BusinessException("category_in_use",
                        $"Esta categoria tem {texto}. Mova os produtos para outra categoria antes de excluir.")
                    .With("productCount", produtos);
            }

            return await _repo.DeleteCategoryAsync(categoryId);
        }
    }
}
