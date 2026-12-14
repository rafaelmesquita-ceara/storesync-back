namespace SharedModels;

// Filtros das listas (query string). Datas são dias inteiros: From e To inclusivos.
// Sort: valor da lista Sorts de cada filtro; prefixo "-" inverte a ordem.

public class SaleFilter
{
    public static readonly string[] Sorts = { "date", "-date", "total", "-total" };

    /// <summary>Referência da venda ou nome do cliente.</summary>
    public string? Search { get; set; }
    public DateTime? From { get; set; }
    public DateTime? To { get; set; }
    public int? Status { get; set; }
    public Guid? EmployeeId { get; set; }
    public Guid? ClientId { get; set; }
    public Guid? CaixaId { get; set; }
    /// <summary>Padrão: "-date" (mais recentes primeiro).</summary>
    public string? Sort { get; set; }
}

/// <summary>Totais do filtro de vendas. Canceladas não entram em Total nem em TicketMedio.</summary>
public class SaleSummary
{
    public int Count { get; set; }
    public decimal Total { get; set; }
    public decimal TicketMedio { get; set; }
    public int Canceladas { get; set; }
}

public static class FinancePrazo
{
    public const string Vencidos = "vencidos";
    public const string Hoje = "hoje";
    public const string Proximos7Dias = "proximos7";
    public static readonly string[] Todos = { Vencidos, Hoje, Proximos7Dias };
}

public class FinanceFilter
{
    public int? Type { get; set; }
    /// <summary>Um ou mais status (?status=1&amp;status=3).</summary>
    public List<int>? Status { get; set; }
    /// <summary>Vencimento a partir de (inclusivo).</summary>
    public DateTime? From { get; set; }
    /// <summary>Vencimento até (inclusivo).</summary>
    public DateTime? To { get; set; }
    /// <summary>Referência ou descrição.</summary>
    public string? Search { get; set; }
    /// <summary>Atalho dos cards: vencidos, hoje ou proximos7 (só títulos em aberto).</summary>
    public string? Prazo { get; set; }
    /// <summary>Só contas do cliente.</summary>
    public Guid? ClientId { get; set; }
}

public class FinanceSummaryBucket
{
    public int Count { get; set; }
    public decimal Total { get; set; }
}

/// <summary>Cards da visão do financeiro. Considera só títulos Abertos.</summary>
public class FinanceSummary
{
    public FinanceSummaryBucket Vencidos { get; set; } = new();
    public FinanceSummaryBucket Hoje { get; set; } = new();
    public FinanceSummaryBucket Proximos7Dias { get; set; } = new();
    public FinanceSummaryBucket EmAberto { get; set; } = new();
}

public static class EstoqueFiltro
{
    public const string Baixo = "baixo";
    public const string Zerado = "zerado";
    public static readonly string[] Todos = { Baixo, Zerado };
}

public class ProductFilter
{
    public static readonly string[] Sorts = { "name", "-name", "price", "-price", "stock", "-stock", "recent" };

    /// <summary>Nome ou código/EAN.</summary>
    public string? Search { get; set; }
    public Guid? CategoryId { get; set; }
    /// <summary>baixo (1 até o limite) ou zerado (≤ 0).</summary>
    public string? Estoque { get; set; }
    public string? Sort { get; set; }
}

/// <summary>Contagens dos chips da lista de produtos (respeitam busca e categoria).</summary>
public class ProductSummary
{
    public int Total { get; set; }
    public int Baixo { get; set; }
    public int Zerado { get; set; }
    public int LimiteBaixo { get; set; }
}

public class ClientFilter
{
    public static readonly string[] Sorts = { "name", "-name", "recent" };

    /// <summary>Nome, código, CPF/CNPJ, telefone ou e-mail.</summary>
    public string? Search { get; set; }
    public int? Status { get; set; }
    public string? Sort { get; set; }
    /// <summary>Busca do PDV: esconde os inativos (bloqueados aparecem, com aviso, e a venda os recusa).</summary>
    public bool? ParaVenda { get; set; }
}

public class EmployeeFilter
{
    /// <summary>Nome ou CPF.</summary>
    public string? Search { get; set; }
    /// <summary>true: só funcionários sem usuário de sistema vinculado.</summary>
    public bool? SemUsuario { get; set; }
}

public class CategoryFilter
{
    public string? Search { get; set; }
}

public class CommissionFilter
{
    public Guid? EmployeeId { get; set; }
    /// <summary>Referência ou nome do funcionário.</summary>
    public string? Search { get; set; }
    /// <summary>Comissões cujo período encosta no intervalo From–To.</summary>
    public DateTime? From { get; set; }
    public DateTime? To { get; set; }
}

public class CaixaFilter
{
    public int? Status { get; set; }
    /// <summary>true: só caixas fechados com sobra ou falta.</summary>
    public bool? ComDiferenca { get; set; }
    /// <summary>Data de abertura a partir de (inclusivo).</summary>
    public DateTime? From { get; set; }
    public DateTime? To { get; set; }
}

/// <summary>Cabeçalho da lista de caixas. Diferencas = sobras − faltas.</summary>
public class CaixaListSummary
{
    public int Count { get; set; }
    public decimal TotalVendas { get; set; }
    public decimal Diferencas { get; set; }
}

public class UserFilter
{
    /// <summary>Login ou nome do funcionário.</summary>
    public string? Search { get; set; }
    /// <summary>admin, gerente ou vendedor.</summary>
    public string? Profile { get; set; }
    public bool? Active { get; set; }
}

public static class GlobalSearchTypes
{
    public const string Products = "products";
    public const string Clients = "clients";
    public const string Sales = "sales";
    public static readonly string[] Todos = { Products, Clients, Sales };
}

public class GlobalSearchResult
{
    public string Query { get; set; } = string.Empty;
    public List<Product> Products { get; set; } = new();
    public List<Client> Clients { get; set; } = new();
    public List<Sale> Sales { get; set; } = new();
}
