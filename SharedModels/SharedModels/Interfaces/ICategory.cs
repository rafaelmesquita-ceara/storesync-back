namespace SharedModels.Interfaces;

public interface ICategoryRepository
{
    Task<DuplicateCheck> FindDuplicateNameAsync(string name, Guid? excludeId);
    Task<PaginatedResult<Category>> SearchCategoriesAsync(CategoryFilter filter, int limit, int offset);
    Task<PaginatedResult<Category>> GetAllCategoriesAsync(int limit = 50, int offset = 0);
    Task<Category?> GetCategoryByIdAsync(Guid categoryId);
    Task<int> CreateCategoryAsync(Category category);
    Task<int> UpdateCategoryAsync(Category category);
    Task<int> DeleteCategoryAsync(Guid categoryId);
    Task<int> CountProductsByCategoryAsync(Guid categoryId);
}

public interface ICategoryService
{
    Task<PaginatedResult<Category>> GetAllCategoriesAsync(int limit = 50, int offset = 0);
    Task<Category?> GetCategoryByIdAsync(Guid categoryId);
    Task<int> CreateCategoryAsync(Category category);
    Task<int> UpdateCategoryAsync(Category category);
    Task<int> DeleteCategoryAsync(Guid categoryId);
}
