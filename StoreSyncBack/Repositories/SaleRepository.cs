using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class SaleRepository : ISaleRepository
    {
        private readonly IDbConnection _db;

        public SaleRepository(IDbConnection db)
        {
            _db = db;
        }

        public Task<PaginatedResult<Sale>> GetAllSalesAsync(int limit = 50, int offset = 0)
            => SearchSalesAsync(new SaleFilter(), limit, offset);

        private static readonly Dictionary<string, string> SaleSorts = new()
        {
            ["date"] = "s.sale_date ASC, s.created_at ASC",
            ["-date"] = "s.sale_date DESC, s.created_at DESC",
            ["total"] = "s.total_amount ASC, s.sale_date DESC",
            ["-total"] = "s.total_amount DESC, s.sale_date DESC",
        };

        private static SqlFiltro MontarFiltro(SaleFilter filter)
        {
            var f = new SqlFiltro()
                .Busca(filter.Search, new[] { "s.referencia", "c.name" })
                .Periodo("s.sale_date", filter.From, filter.To);
            if (filter.Status.HasValue) f.E("s.status = @Status", "Status", filter.Status.Value);
            if (filter.EmployeeId.HasValue) f.E("s.employee_id = @EmployeeId", "EmployeeId", filter.EmployeeId.Value);
            if (filter.ClientId.HasValue) f.E("s.client_id = @ClientId", "ClientId", filter.ClientId.Value);
            if (filter.CaixaId.HasValue) f.E("s.caixa_id = @CaixaId", "CaixaId", filter.CaixaId.Value);
            return f;
        }

        public async Task<PaginatedResult<Sale>> SearchSalesAsync(SaleFilter filter, int limit, int offset)
        {
            var f = MontarFiltro(filter);
            f.Params.Add("Limit", limit);
            f.Params.Add("Offset", offset);

            var totalCount = await _db.ExecuteScalarAsync<int>($@"
                SELECT COUNT(*)
                FROM sale s
                LEFT JOIN client c ON c.client_id = s.client_id
                {f.Where};", f.Params);

            var sql = $@"
                SELECT
                    s.sale_id AS SaleId,
                    s.referencia AS Referencia,
                    s.employee_id AS EmployeeId,
                    s.client_id AS ClientId,
                    s.caixa_id AS CaixaId,
                    s.discount AS Discount,
                    s.addition AS Addition,
                    s.total_amount AS TotalAmount,
                    s.troco AS Troco,
                    s.status AS Status,
                    s.sale_date AS SaleDate,
                    s.created_at AS CreatedAt,
                    COALESCE((SELECT SUM(si.cost_price * si.quantity)
                               FROM sale_item si WHERE si.sale_id = s.sale_id), 0) AS TotalCostSnapshot,
                    COALESCE((SELECT SUM(si.quantity) FROM sale_item si WHERE si.sale_id = s.sale_id), 0)::int AS ItemsCount,
                    (SELECT string_agg(DISTINCT pm.name, ' + ')
                       FROM sale_payment sp
                       JOIN payment_method pm ON pm.payment_method_id = sp.payment_method_id
                      WHERE sp.sale_id = s.sale_id) AS PaymentMethodsLabel,
                    e.name AS Name,
                    e.employee_id AS EmployeeId,
                    e.cpf AS Cpf,
                    e.role AS Role,
                    e.commission_rate AS CommissionRate,
                    e.created_at AS CreatedAt,
                    TRUE AS _splitClient,
                    c.client_id AS ClientId,
                    c.reference AS Reference,
                    c.name AS Name,
                    c.status AS Status
                FROM sale s
                JOIN employee e ON s.employee_id = e.employee_id
                LEFT JOIN client c ON c.client_id = s.client_id
                {f.Where}
                ORDER BY {SqlFiltro.OrderBy(filter.Sort, SaleSorts, SaleSorts["-date"])}
                LIMIT @Limit OFFSET @Offset;
            ";

            var sales = await _db.QueryAsync<Sale, Employee, Client, Sale>(
                sql,
                (sale, employee, client) =>
                {
                    sale.Employee = employee;
                    if (client != null && client.ClientId != Guid.Empty)
                        sale.Client = client;
                    return sale;
                },
                f.Params,
                splitOn: "Name,_splitClient"
            );

            return new PaginatedResult<Sale>
            {
                Items = sales,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        public async Task<SaleSummary> GetSalesSummaryAsync(SaleFilter filter)
        {
            var f = MontarFiltro(filter);
            var resumo = await _db.QuerySingleAsync<SaleSummary>($@"
                SELECT
                    COUNT(*) FILTER (WHERE s.status <> {SaleStatus.Cancelada})::int AS Count,
                    COALESCE(SUM(s.total_amount) FILTER (WHERE s.status <> {SaleStatus.Cancelada}), 0) AS Total,
                    COUNT(*) FILTER (WHERE s.status = {SaleStatus.Cancelada})::int AS Canceladas
                FROM sale s
                LEFT JOIN client c ON c.client_id = s.client_id
                {f.Where};", f.Params);

            resumo.TicketMedio = resumo.Count == 0 ? 0m : Math.Round(resumo.Total / resumo.Count, 2);
            return resumo;
        }

        public async Task<Sale?> GetSaleByIdAsync(Guid saleId)
        {
            var sqlSale = @"
                SELECT
                    s.sale_id AS SaleId,
                    s.referencia AS Referencia,
                    s.employee_id AS EmployeeId,
                    s.client_id AS ClientId,
                    s.caixa_id AS CaixaId,
                    s.discount AS Discount,
                    s.addition AS Addition,
                    s.total_amount AS TotalAmount,
                    s.troco AS Troco,
                    s.status AS Status,
                    s.sale_date AS SaleDate,
                    s.created_at AS CreatedAt,
                    e.name AS Name,
                    e.employee_id AS EmployeeId,
                    e.cpf AS Cpf,
                    e.role AS Role,
                    e.commission_rate AS CommissionRate,
                    e.created_at AS CreatedAt
                FROM sale s
                JOIN employee e ON s.employee_id = e.employee_id
                WHERE s.sale_id = @Id;
            ";

            var result = await _db.QueryAsync<Sale, Employee, Sale>(
                sqlSale,
                (sale, employee) =>
                {
                    sale.Employee = employee;
                    return sale;
                },
                new { Id = saleId },
                splitOn: "Name"
            );

            var sale = result.FirstOrDefault();
            if (sale == null)
                return null;

            var sqlItems = @"
                SELECT
                    si.sale_item_id AS SaleItemId,
                    si.sale_id AS SaleId,
                    si.product_id AS ProductId,
                    si.quantity AS Quantity,
                    si.discount AS Discount,
                    si.addition AS Addition,
                    si.total_price AS TotalPrice,
                    si.cost_price AS CostPrice,
                    si.created_at AS CreatedAt,
                    p.reference AS Reference,
                    p.product_id AS ProductId,
                    p.name AS Name,
                    p.category_id AS CategoryId,
                    p.price AS Price,
                    p.cost_price AS CostPrice,
                    p.stock_quantity AS StockQuantity,
                    p.created_at AS CreatedAt
                FROM sale_item si
                JOIN product p ON si.product_id = p.product_id
                WHERE si.sale_id = @Id;
            ";

            var items = await _db.QueryAsync<SaleItem, Product, SaleItem>(
                sqlItems,
                (item, product) =>
                {
                    item.Product = product;
                    return item;
                },
                new { Id = saleId },
                splitOn: "Reference"
            );

            sale.Items = items.ToList();

            var sqlPayments = @"
                SELECT
                    sp.sale_payment_id   AS SalePaymentId,
                    sp.sale_id           AS SaleId,
                    sp.payment_method_id AS PaymentMethodId,
                    sp.amount            AS Amount,
                    sp.installments      AS Installments,
                    sp.surcharge_applied AS SurchargeApplied,
                    sp.surcharge_amount  AS SurchargeAmount,
                    sp.created_at        AS CreatedAt,
                    pm.name              AS Name,
                    pm.payment_method_id AS PaymentMethodId,
                    pm.type              AS Type,
                    pm.status            AS Status,
                    pm.created_at        AS CreatedAt,
                    pm.updated_at        AS UpdatedAt
                FROM sale_payment sp
                JOIN payment_method pm ON sp.payment_method_id = pm.payment_method_id
                WHERE sp.sale_id = @Id
                ORDER BY sp.created_at;
            ";

            var payments = await _db.QueryAsync<SalePayment, PaymentMethod, SalePayment>(
                sqlPayments,
                (payment, pm) =>
                {
                    payment.PaymentMethod = pm;
                    return payment;
                },
                new { Id = saleId },
                splitOn: "Name"
            );

            sale.Payments = payments.ToList();
            return sale;
        }

        public async Task<Guid> CreateSaleAsync(Sale sale)
        {
            if (sale.SaleId == Guid.Empty)
                sale.SaleId = Guid.NewGuid();

            sale.CreatedAt = BrazilDateTime.Now;

            if (sale.SaleDate == default)
                sale.SaleDate = BrazilDateTime.Now;

            sale.Status = SaleStatus.Aberta;

            const string insertSale = @"
                INSERT INTO sale (sale_id, employee_id, client_id, caixa_id, discount, addition, total_amount, status, sale_date, created_at)
                VALUES (@SaleId, @EmployeeId, @ClientId, @CaixaId, @Discount, @Addition, @TotalAmount, @Status, @SaleDate, @CreatedAt)
                RETURNING referencia;
            ";

            sale.Referencia = await _db.ExecuteScalarAsync<string>(insertSale, sale);
            return sale.SaleId;
        }

        public async Task<int> UpdateSaleAsync(Sale sale)
        {
            var sql = @"
                UPDATE sale
                SET
                    employee_id  = @EmployeeId,
                    client_id    = @ClientId,
                    discount     = @Discount,
                    addition     = @Addition,
                    total_amount = @TotalAmount,
                    troco        = @Troco
                WHERE sale_id = @SaleId AND status = @StatusAberta;
            ";

            return await _db.ExecuteAsync(sql, new
            {
                sale.EmployeeId,
                sale.ClientId,
                sale.Discount,
                sale.Addition,
                sale.TotalAmount,
                sale.Troco,
                sale.SaleId,
                StatusAberta = SaleStatus.Aberta
            });
        }

        public async Task<int> FinalizeSaleAsync(Guid saleId, decimal troco = 0)
        {
            if (_db.State != ConnectionState.Open)
                _db.Open();

            using var transaction = _db.BeginTransaction();

            try
            {
                var sale = (await _db.QueryAsync<Sale>(
                    "SELECT sale_id AS SaleId, status AS Status FROM sale WHERE sale_id = @Id;",
                    new { Id = saleId }, transaction)).FirstOrDefault();

                if (sale == null)
                    throw new ArgumentException("Venda não encontrada.");
                if (sale.Status != SaleStatus.Aberta)
                    throw new InvalidOperationException("Apenas vendas em aberto podem ser finalizadas.");

                var items = await _db.QueryAsync<SaleItem>(
                    @"SELECT sale_item_id AS SaleItemId, product_id AS ProductId, quantity AS Quantity
                      FROM sale_item WHERE sale_id = @Id;",
                    new { Id = saleId }, transaction);

                var itemList = items.ToList();
                if (itemList.Count == 0)
                    throw new InvalidOperationException("A venda deve conter pelo menos um item para ser finalizada.");

                foreach (var item in itemList)
                {
                    var stock = await _db.ExecuteScalarAsync<int>(
                        "SELECT stock_quantity FROM product WHERE product_id = @Id FOR UPDATE;",
                        new { Id = item.ProductId }, transaction);

                    if (item.Quantity > stock)
                        throw new InvalidOperationException($"Estoque insuficiente para o produto {item.ProductId}.");

                    await _db.ExecuteAsync(
                        "UPDATE product SET stock_quantity = stock_quantity - @Qty WHERE product_id = @Id;",
                        new { Qty = item.Quantity, Id = item.ProductId }, transaction);

                    await ProductRepository.InserirMovimentoAsync(_db, new StockMovement
                    {
                        ProductId = item.ProductId,
                        Type = StockMovementType.Venda,
                        Quantity = -item.Quantity,
                        StockBefore = stock,
                        StockAfter = stock - item.Quantity,
                        Reason = "Venda",
                        SaleId = saleId
                    }, transaction);
                }

                var affected = await _db.ExecuteAsync(
                    "UPDATE sale SET status = @Status, troco = @Troco WHERE sale_id = @Id;",
                    new { Status = SaleStatus.Finalizada, Troco = troco, Id = saleId }, transaction);

                transaction.Commit();
                return affected;
            }
            catch
            {
                transaction.Rollback();
                throw;
            }
        }

        public async Task<int> CancelSaleAsync(Guid saleId)
        {
            if (_db.State != ConnectionState.Open)
                _db.Open();

            using var transaction = _db.BeginTransaction();

            try
            {
                var sale = (await _db.QueryAsync<Sale>(
                    "SELECT sale_id AS SaleId, status AS Status FROM sale WHERE sale_id = @Id;",
                    new { Id = saleId }, transaction)).FirstOrDefault();

                if (sale == null)
                    throw new ArgumentException("Venda não encontrada.");
                if (sale.Status == SaleStatus.Cancelada)
                    throw new InvalidOperationException("Esta venda já está cancelada.");

                if (sale.Status == SaleStatus.Finalizada)
                {
                    var items = await _db.QueryAsync<SaleItem>(
                        @"SELECT sale_item_id AS SaleItemId, product_id AS ProductId, quantity AS Quantity
                          FROM sale_item WHERE sale_id = @Id;",
                        new { Id = saleId }, transaction);

                    foreach (var item in items)
                    {
                        var depois = await _db.ExecuteScalarAsync<int>(
                            "UPDATE product SET stock_quantity = stock_quantity + @Qty WHERE product_id = @Id RETURNING stock_quantity;",
                            new { Qty = item.Quantity, Id = item.ProductId }, transaction);

                        await ProductRepository.InserirMovimentoAsync(_db, new StockMovement
                        {
                            ProductId = item.ProductId,
                            Type = StockMovementType.CancelamentoVenda,
                            Quantity = item.Quantity,
                            StockBefore = depois - item.Quantity,
                            StockAfter = depois,
                            Reason = "Cancelamento de venda",
                            SaleId = saleId
                        }, transaction);
                    }
                }

                var affected = await _db.ExecuteAsync(
                    "UPDATE sale SET status = @Status, addition = 0, troco = 0 WHERE sale_id = @Id;",
                    new { Status = SaleStatus.Cancelada, Id = saleId }, transaction);

                transaction.Commit();
                return affected;
            }
            catch
            {
                transaction.Rollback();
                throw;
            }
        }

        public async Task<decimal> GetTotalSalesByEmployeeAndPeriodAsync(Guid employeeId, DateTime startDate, DateTime endDate)
        {
            var sql = @"
                SELECT COALESCE(SUM(total_amount), 0)
                FROM sale
                WHERE employee_id = @EmployeeId
                  AND sale_date::date >= @StartDate
                  AND sale_date::date <= @EndDate
                  AND status != @StatusCancelada;
            ";

            return await _db.ExecuteScalarAsync<decimal>(sql, new
            {
                EmployeeId = employeeId,
                StartDate = startDate.Date,
                EndDate = endDate.Date,
                StatusCancelada = SaleStatus.Cancelada
            });
        }

        public async Task<IEnumerable<Sale>> GetSalesByPeriodAsync(DateTime startDate, DateTime endDate)
        {
            var sql = @"
                SELECT 
                    s.sale_id AS SaleId,
                    s.referencia AS Referencia,
                    s.discount AS Discount,
                    s.addition AS Addition,
                    s.total_amount AS TotalAmount,
                    s.status AS Status,
                    s.sale_date AS SaleDate,
                    e.employee_id AS EmployeeId,
                    e.name AS Name
                FROM sale s
                LEFT JOIN employee e ON e.employee_id = s.employee_id
                WHERE s.sale_date::date >= @StartDate AND s.sale_date::date <= @EndDate
                  AND s.status = @Status
                ORDER BY s.sale_date ASC;
            ";

            var result = await _db.QueryAsync<Sale, Employee, Sale>(
                sql,
                (sale, employee) =>
                {
                    sale.Employee = employee;
                    return sale;
                },
                new { StartDate = startDate.Date, EndDate = endDate.Date, Status = SaleStatus.Finalizada },
                splitOn: "EmployeeId"
            );
            return result;
        }
    }
}
