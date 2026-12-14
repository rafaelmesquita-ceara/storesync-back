namespace SharedModels.Interfaces;

// Consultas das listas com busca/filtro/ordenação no servidor (app mobile/web).
// Ficam fora das interfaces I*Service para não obrigar os services do desktop a implementá-las.
// Filtro inválido → ArgumentException com o nome do campo (400 com "field").

public interface ISaleQueryService
{
    Task<PaginatedResult<Sale>> SearchSalesAsync(SaleFilter filter, int limit = 50, int offset = 0);
    Task<SaleSummary> GetSalesSummaryAsync(SaleFilter filter);
}

public interface IFinanceQueryService
{
    Task<PaginatedResult<Finance>> SearchFinanceAsync(FinanceFilter filter, int limit = 50, int offset = 0);
    Task<FinanceSummary> GetFinanceSummaryAsync(int? type);
}

public interface IProductQueryService
{
    Task<PaginatedResult<Product>> SearchProductsAsync(ProductFilter filter, int limit = 50, int offset = 0);
    Task<ProductSummary> GetProductSummaryAsync(ProductFilter filter);
}

public interface IClientQueryService
{
    Task<PaginatedResult<Client>> SearchClientsAsync(ClientFilter filter, int limit = 50, int offset = 0);
}

public interface IEmployeeQueryService
{
    Task<PaginatedResult<Employee>> SearchEmployeesAsync(EmployeeFilter filter, int limit = 50, int offset = 0);
}

public interface ICategoryQueryService
{
    Task<PaginatedResult<Category>> SearchCategoriesAsync(CategoryFilter filter, int limit = 50, int offset = 0);
}

public interface ICommissionQueryService
{
    Task<PaginatedResult<Commission>> SearchCommissionsAsync(CommissionFilter filter, int limit = 50, int offset = 0);
}

public interface ICaixaQueryService
{
    Task<PaginatedResult<Caixa>> SearchAsync(CaixaFilter filter, int limit = 50, int offset = 0);
    Task<CaixaListSummary> GetListSummaryAsync(CaixaFilter filter);
}

public interface IUserQueryService
{
    Task<PaginatedResult<User>> SearchUsersAsync(UserFilter filter, int limit = 50, int offset = 0);
}

/// <summary>Busca global (command palette): produtos, clientes e vendas.</summary>
public interface IGlobalSearchService
{
    /// <param name="q">Termo; com menos de 2 caracteres devolve vazio.</param>
    /// <param name="types">Lista separada por vírgula (products,clients,sales); vazio = todos.</param>
    /// <param name="limit">Máximo por tipo (padrão 5, teto 20).</param>
    Task<GlobalSearchResult> SearchAsync(string? q, string? types, int limit = 5);
}
