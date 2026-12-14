using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    /// <summary>Agregações do Início e dos Dashboards. Vendas contam pela sale_date; o financeiro, pela liquidação.</summary>
    public class DashboardRepository : IDashboardRepository
    {
        private readonly IDbConnection _db;

        public DashboardRepository(IDbConnection db)
        {
            _db = db;
        }

        private static string Trunc(string granularidade) => granularidade == "hour" ? "hour" : "day";

        public async Task<DashSalesTotals> GetSalesTotalsAsync(DateTime from, DateTime to, Guid? employeeId = null)
        {
            return await _db.QuerySingleAsync<DashSalesTotals>($@"
                SELECT
                    COUNT(*) FILTER (WHERE s.status = {SaleStatus.Finalizada})::int                    AS Count,
                    COALESCE(SUM(s.total_amount) FILTER (WHERE s.status = {SaleStatus.Finalizada}), 0)  AS Total,
                    COALESCE(SUM(i.itens) FILTER (WHERE s.status = {SaleStatus.Finalizada}), 0)::int    AS Itens,
                    COALESCE(SUM(s.discount + i.descontos) FILTER (WHERE s.status = {SaleStatus.Finalizada}), 0) AS Descontos,
                    COUNT(*) FILTER (WHERE s.status = {SaleStatus.Cancelada})::int                     AS Canceladas
                FROM sale s
                LEFT JOIN LATERAL (
                    SELECT COALESCE(SUM(quantity), 0) AS itens, COALESCE(SUM(discount), 0) AS descontos
                    FROM sale_item WHERE sale_id = s.sale_id
                ) i ON TRUE
                WHERE s.sale_date >= @From AND s.sale_date < @To
                  AND (CAST(@EmployeeId AS uuid) IS NULL OR s.employee_id = @EmployeeId);",
                new { From = from, To = to, EmployeeId = employeeId });
        }

        public Task<IEnumerable<DashPoint>> GetSalesSeriesAsync(DateTime from, DateTime to, string granularidade) =>
            _db.QueryAsync<DashPoint>($@"
                SELECT date_trunc('{Trunc(granularidade)}', sale_date) AS Quando,
                       SUM(total_amount) AS Valor, COUNT(*)::int AS Quantidade
                FROM sale
                WHERE status = {SaleStatus.Finalizada} AND sale_date >= @From AND sale_date < @To
                GROUP BY 1 ORDER BY 1;", new { From = from, To = to });

        public Task<IEnumerable<DashRanking>> GetTopProductsAsync(DateTime from, DateTime to, int limit) =>
            _db.QueryAsync<DashRanking>($@"
                SELECT p.product_id AS Id, p.name AS Nome, SUM(i.quantity)::int AS Quantidade,
                       SUM(i.total_price) AS Total, p.stock_quantity AS Estoque
                FROM sale_item i
                JOIN sale s ON s.sale_id = i.sale_id
                JOIN product p ON p.product_id = i.product_id
                WHERE s.status = {SaleStatus.Finalizada} AND s.sale_date >= @From AND s.sale_date < @To
                GROUP BY p.product_id, p.name, p.stock_quantity
                ORDER BY Quantidade DESC, Total DESC
                LIMIT @Limit;", new { From = from, To = to, Limit = limit });

        public Task<DashRanking?> GetTopEmployeeAsync(DateTime from, DateTime to) =>
            _db.QueryFirstOrDefaultAsync<DashRanking?>($@"
                SELECT e.employee_id AS Id, e.name AS Nome, COUNT(*)::int AS Quantidade, SUM(s.total_amount) AS Total
                FROM sale s
                JOIN employee e ON e.employee_id = s.employee_id
                WHERE s.status = {SaleStatus.Finalizada} AND s.sale_date >= @From AND s.sale_date < @To
                GROUP BY e.employee_id, e.name
                ORDER BY Total DESC
                LIMIT 1;", new { From = from, To = to });

        public Task<IEnumerable<DashRanking>> GetPaymentShareAsync(DateTime from, DateTime to) =>
            _db.QueryAsync<DashRanking>($@"
                SELECT pm.payment_method_id AS Id, pm.name AS Nome, COUNT(*)::int AS Quantidade, SUM(sp.amount) AS Total
                FROM sale_payment sp
                JOIN sale s ON s.sale_id = sp.sale_id
                JOIN payment_method pm ON pm.payment_method_id = sp.payment_method_id
                WHERE s.status = {SaleStatus.Finalizada} AND s.sale_date >= @From AND s.sale_date < @To
                GROUP BY pm.payment_method_id, pm.name
                ORDER BY Total DESC;", new { From = from, To = to });

        public Task<DashStock> GetStockAsync(int limiteBaixo) =>
            _db.QuerySingleAsync<DashStock>(@"
                SELECT COUNT(*)::int                                                              AS Produtos,
                       COUNT(DISTINCT category_id)::int                                           AS Categorias,
                       COUNT(*) FILTER (WHERE stock_quantity <= 0)::int                           AS Zerados,
                       COUNT(*) FILTER (WHERE stock_quantity > 0 AND stock_quantity <= COALESCE(min_stock, @Limite))::int AS Baixos,
                       COUNT(*) FILTER (WHERE min_stock IS NOT NULL)::int                         AS ComMinimoProprio,
                       COALESCE(SUM(price * stock_quantity) FILTER (WHERE stock_quantity > 0), 0) AS ValorEmEstoque
                FROM product;", new { Limite = limiteBaixo });

        public Task<IEnumerable<DashRanking>> GetUnitsByCategoryAsync(DateTime from, DateTime to) =>
            _db.QueryAsync<DashRanking>($@"
                SELECT c.category_id AS Id, COALESCE(c.name, 'Sem categoria') AS Nome,
                       SUM(i.quantity)::int AS Quantidade, SUM(i.total_price) AS Total
                FROM sale_item i
                JOIN sale s ON s.sale_id = i.sale_id
                JOIN product p ON p.product_id = i.product_id
                LEFT JOIN category c ON c.category_id = p.category_id
                WHERE s.status = {SaleStatus.Finalizada} AND s.sale_date >= @From AND s.sale_date < @To
                GROUP BY c.category_id, c.name
                ORDER BY Quantidade DESC;", new { From = from, To = to });

        public Task<IEnumerable<DashRanking>> GetRestockAsync(int limiteBaixo, DateTime from, DateTime to, int limit) =>
            _db.QueryAsync<DashRanking>($@"
                SELECT p.product_id AS Id, p.name AS Nome, p.stock_quantity AS Estoque,
                       COALESCE(v.qtd, 0)::int AS Quantidade
                FROM product p
                LEFT JOIN (
                    SELECT i.product_id, SUM(i.quantity) AS qtd
                    FROM sale_item i JOIN sale s ON s.sale_id = i.sale_id
                    WHERE s.status = {SaleStatus.Finalizada} AND s.sale_date >= @From AND s.sale_date < @To
                    GROUP BY i.product_id
                ) v ON v.product_id = p.product_id
                WHERE p.stock_quantity <= COALESCE(p.min_stock, @Limite)
                ORDER BY (p.stock_quantity <= 0) DESC, COALESCE(v.qtd, 0) DESC, p.stock_quantity, p.name
                LIMIT @Max;", new { Limite = limiteBaixo, From = from, To = to, Max = limit });

        public Task<DashFinanceTotals> GetSettledAsync(DateTime from, DateTime to) =>
            _db.QuerySingleAsync<DashFinanceTotals>($@"
                SELECT COALESCE(SUM(settled_amount) FILTER (WHERE type = {FinanceType.Receber}), 0) AS Recebido,
                       COALESCE(SUM(settled_amount) FILTER (WHERE type = {FinanceType.Pagar}), 0)   AS Pago
                FROM finance
                WHERE settled_at >= @From AND settled_at < @To AND settled_amount IS NOT NULL;",
                new { From = from, To = to });

        public Task<IEnumerable<DashPoint>> GetSettledSeriesAsync(DateTime from, DateTime to, string granularidade) =>
            _db.QueryAsync<DashPoint>($@"
                SELECT date_trunc('{Trunc(granularidade)}', settled_at) AS Quando,
                       SUM(CASE WHEN type = {FinanceType.Receber} THEN settled_amount ELSE -settled_amount END) AS Valor,
                       COUNT(*)::int AS Quantidade
                FROM finance
                WHERE settled_at >= @From AND settled_at < @To AND settled_amount IS NOT NULL
                GROUP BY 1 ORDER BY 1;", new { From = from, To = to });

        public Task<DashOpenTotals> GetOpenAsync(DateTime? dueFrom, DateTime? dueTo) =>
            _db.QuerySingleAsync<DashOpenTotals>($@"
                SELECT COUNT(*) FILTER (WHERE type = {FinanceType.Receber})::int              AS ReceberCount,
                       COALESCE(SUM(amount) FILTER (WHERE type = {FinanceType.Receber}), 0)   AS Receber,
                       COUNT(*) FILTER (WHERE type = {FinanceType.Pagar})::int                AS PagarCount,
                       COALESCE(SUM(amount) FILTER (WHERE type = {FinanceType.Pagar}), 0)     AS Pagar,
                       MIN(due_date)                                                          AS MaisAntigo
                FROM finance
                WHERE status = {FinanceStatus.Aberto}
                  AND (CAST(@DueFrom AS timestamp) IS NULL OR due_date >= @DueFrom)
                  AND (CAST(@DueTo AS timestamp) IS NULL OR due_date < @DueTo);",
                new { DueFrom = dueFrom, DueTo = dueTo });

        public Task<IEnumerable<Finance>> GetUpcomingAsync(DateTime today, int limit) =>
            _db.QueryAsync<Finance>($@"
                SELECT finance_id AS FinanceId, reference AS Reference, description AS Description, amount AS Amount,
                       due_date AS DueDate, status AS Status, type AS Type, title_type AS TitleType
                FROM finance
                WHERE status = {FinanceStatus.Aberto} AND due_date >= @Today
                ORDER BY due_date, created_at
                LIMIT @Limit;", new { Today = today, Limit = limit });
    }
}
