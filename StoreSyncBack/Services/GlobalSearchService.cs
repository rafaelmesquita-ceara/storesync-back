using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Services
{
    /// <summary>Busca global do app (command palette): poucos resultados de cada tipo, sem paginação.</summary>
    public class GlobalSearchService : IGlobalSearchService
    {
        private const int TamanhoMinimo = 2;
        private const int LimitePadrao = 5;
        private const int LimiteMaximo = 20;

        private readonly IProductRepository _productRepo;
        private readonly IClientRepository _clientRepo;
        private readonly ISaleRepository _saleRepo;

        public GlobalSearchService(IProductRepository productRepo, IClientRepository clientRepo, ISaleRepository saleRepo)
        {
            _productRepo = productRepo;
            _clientRepo = clientRepo;
            _saleRepo = saleRepo;
        }

        public async Task<GlobalSearchResult> SearchAsync(string? q, string? types, int limit = LimitePadrao,
            IReadOnlyCollection<string>? permitidos = null)
        {
            var termo = FiltroValidacao.Busca(q);
            var tipos = LerTipos(types);
            // Módulo sem acesso some da busca (design: "Sem permissão").
            if (permitidos != null)
                tipos.IntersectWith(permitidos);
            var result = new GlobalSearchResult { Query = termo ?? string.Empty };

            if (termo == null || termo.Length < TamanhoMinimo)
                return result;

            var max = limit <= 0 ? LimitePadrao : Math.Min(limit, LimiteMaximo);

            // Sequencial: os repositórios compartilham a mesma conexão (scoped).
            if (tipos.Contains(GlobalSearchTypes.Products))
                result.Products = (await _productRepo.SearchProductsAsync(new ProductFilter { Search = termo }, 0, max, 0)).Items.ToList();

            if (tipos.Contains(GlobalSearchTypes.Clients))
                result.Clients = (await _clientRepo.SearchClientsAsync(new ClientFilter { Search = termo }, max, 0)).Items.ToList();

            if (tipos.Contains(GlobalSearchTypes.Sales))
                result.Sales = (await _saleRepo.SearchSalesAsync(new SaleFilter { Search = termo }, max, 0)).Items.ToList();

            return result;
        }

        private static HashSet<string> LerTipos(string? types)
        {
            if (string.IsNullOrWhiteSpace(types))
                return GlobalSearchTypes.Todos.ToHashSet();

            var tipos = new HashSet<string>();
            foreach (var parte in types.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
                tipos.Add(FiltroValidacao.Opcao(parte, GlobalSearchTypes.Todos, "types")!);
            return tipos;
        }
    }
}
