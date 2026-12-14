using System.Data;
using Dapper;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class CaixaRepository : ICaixaRepository
    {
        private readonly IDbConnection _db;

        public CaixaRepository(IDbConnection db)
        {
            _db = db;
        }

        public Task<PaginatedResult<Caixa>> GetAllAsync(int limit, int offset)
            => SearchAsync(new CaixaFilter(), limit, offset);

        // Caixa aberto ainda não tem total_vendas gravado (só no fechamento): calcula ao vivo.
        private static readonly string TotalVendasAoVivo = $@"
            CASE WHEN cx.status = {CaixaStatus.Aberto}
                 THEN (SELECT COALESCE(SUM(s.total_amount), 0) FROM sale s
                       WHERE s.caixa_id = cx.caixa_id AND s.status = {SaleStatus.Finalizada})
                 ELSE cx.total_vendas END";

        private static SqlFiltro MontarFiltro(CaixaFilter filter)
        {
            var f = new SqlFiltro().Periodo("cx.data_abertura", filter.From, filter.To);
            if (filter.Status.HasValue) f.E("cx.status = @Status", "Status", filter.Status.Value);
            if (filter.ComDiferenca == true)
                f.E($"cx.status = {CaixaStatus.Fechado}")
                 .E("(COALESCE(cx.valor_faltante, 0) <> 0 OR COALESCE(cx.valor_sobra, 0) <> 0)");
            return f;
        }

        public async Task<PaginatedResult<Caixa>> SearchAsync(CaixaFilter filter, int limit, int offset)
        {
            var f = MontarFiltro(filter);
            var totalCount = await _db.ExecuteScalarAsync<int>($"SELECT COUNT(*) FROM caixa cx {f.Where};", f.Params);

            f.Params.Add("Limit", limit);
            f.Params.Add("Offset", offset);
            var sql = $@"
                SELECT
                    cx.caixa_id         AS CaixaId,
                    cx.referencia       AS Referencia,
                    cx.valor_abertura   AS ValorAbertura,
                    cx.valor_fechamento AS ValorFechamento,
                    {TotalVendasAoVivo} AS TotalVendas,
                    cx.total_sangrias   AS TotalSangrias,
                    cx.total_suprimentos AS TotalSuprimentos,
                    cx.valor_faltante   AS ValorFaltante,
                    cx.valor_sobra      AS ValorSobra,
                    cx.status           AS Status,
                    cx.data_abertura    AS DataAbertura,
                    cx.data_fechamento  AS DataFechamento,
                    cx.observacao_fechamento AS ObservacaoFechamento
                FROM caixa cx
                {f.Where}
                ORDER BY cx.data_abertura DESC
                LIMIT @Limit OFFSET @Offset;
            ";

            var items = await _db.QueryAsync<Caixa>(sql, f.Params);

            return new PaginatedResult<Caixa>
            {
                Items = items,
                TotalCount = totalCount,
                Limit = limit,
                Offset = offset
            };
        }

        public async Task<CaixaListSummary> GetListSummaryAsync(CaixaFilter filter)
        {
            var f = MontarFiltro(filter);
            return await _db.QuerySingleAsync<CaixaListSummary>($@"
                SELECT
                    COUNT(*)::int AS Count,
                    COALESCE(SUM({TotalVendasAoVivo}), 0) AS TotalVendas,
                    COALESCE(SUM(COALESCE(cx.valor_sobra, 0) - COALESCE(cx.valor_faltante, 0)), 0) AS Diferencas
                FROM caixa cx
                {f.Where};", f.Params);
        }

        public async Task<Caixa?> GetByIdAsync(Guid id)
        {
            var sql = @"
                SELECT
                    caixa_id         AS CaixaId,
                    referencia       AS Referencia,
                    valor_abertura   AS ValorAbertura,
                    valor_fechamento AS ValorFechamento,
                    total_vendas     AS TotalVendas,
                    total_sangrias   AS TotalSangrias,
                    total_suprimentos AS TotalSuprimentos,
                    valor_faltante   AS ValorFaltante,
                    valor_sobra      AS ValorSobra,
                    status           AS Status,
                    data_abertura    AS DataAbertura,
                    data_fechamento  AS DataFechamento,
                    observacao_fechamento AS ObservacaoFechamento
                FROM caixa
                WHERE caixa_id = @Id;
            ";

            var caixa = await _db.QueryFirstOrDefaultAsync<Caixa>(sql, new { Id = id });
            if (caixa == null) return null;

            caixa.Vendas = (await GetVendasByCaixaAsync(id)).ToList();
            caixa.Movimentacoes = (await GetMovimentacoesByCaixaAsync(id)).ToList();

            return caixa;
        }

        public async Task<Caixa?> GetCaixaAbertoAsync()
        {
            var sql = @"
                SELECT
                    caixa_id         AS CaixaId,
                    referencia       AS Referencia,
                    valor_abertura   AS ValorAbertura,
                    valor_fechamento AS ValorFechamento,
                    total_vendas     AS TotalVendas,
                    total_sangrias   AS TotalSangrias,
                    total_suprimentos AS TotalSuprimentos,
                    valor_faltante   AS ValorFaltante,
                    valor_sobra      AS ValorSobra,
                    status           AS Status,
                    data_abertura    AS DataAbertura,
                    data_fechamento  AS DataFechamento,
                    observacao_fechamento AS ObservacaoFechamento
                FROM caixa
                WHERE status = @Status
                LIMIT 1;
            ";

            return await _db.QueryFirstOrDefaultAsync<Caixa>(sql, new { Status = CaixaStatus.Aberto });
        }

        public async Task<Guid> CreateAsync(Caixa caixa)
        {
            if (caixa.CaixaId == Guid.Empty)
                caixa.CaixaId = Guid.NewGuid();

            if (caixa.DataAbertura == default)
                caixa.DataAbertura = BrazilDateTime.Now;

            var sql = @"
                INSERT INTO caixa (caixa_id, referencia, valor_abertura, status, data_abertura)
                VALUES (@CaixaId, @Referencia, @ValorAbertura, @Status, @DataAbertura);
            ";

            await _db.ExecuteAsync(sql, caixa);
            return caixa.CaixaId;
        }

        public async Task<int> FecharAsync(Guid id, decimal valorFechamento, decimal totalVendas, decimal totalSangrias, decimal totalSuprimentos, decimal? valorFaltante, decimal? valorSobra, string? observacao)
        {
            var sql = @"
                UPDATE caixa SET
                    status            = @Status,
                    valor_fechamento  = @ValorFechamento,
                    total_vendas      = @TotalVendas,
                    total_sangrias    = @TotalSangrias,
                    total_suprimentos = @TotalSuprimentos,
                    valor_faltante    = @ValorFaltante,
                    valor_sobra       = @ValorSobra,
                    observacao_fechamento = @Observacao,
                    data_fechamento   = @DataFechamento
                WHERE caixa_id = @Id AND status = @StatusAberto;
            ";

            return await _db.ExecuteAsync(sql, new
            {
                Id = id,
                Status = CaixaStatus.Fechado,
                ValorFechamento = valorFechamento,
                TotalVendas = totalVendas,
                TotalSangrias = totalSangrias,
                TotalSuprimentos = totalSuprimentos,
                ValorFaltante = valorFaltante,
                ValorSobra = valorSobra,
                Observacao = observacao,
                DataFechamento = BrazilDateTime.Now,
                StatusAberto = CaixaStatus.Aberto
            });
        }

        public async Task<int> AddMovimentacaoAsync(MovimentacaoCaixa mov)
        {
            if (mov.MovimentacaoCaixaId == Guid.Empty)
                mov.MovimentacaoCaixaId = Guid.NewGuid();

            if (mov.CreatedAt == default)
                mov.CreatedAt = BrazilDateTime.Now;

            var sql = @"
                INSERT INTO movimentacao_caixa (movimentacao_caixa_id, caixa_id, tipo, descricao, valor, created_at)
                VALUES (@MovimentacaoCaixaId, @CaixaId, @Tipo, @Descricao, @Valor, @CreatedAt);
            ";

            return await _db.ExecuteAsync(sql, mov);
        }

        public async Task<IEnumerable<Sale>> GetVendasByCaixaAsync(Guid caixaId)
        {
            var sql = @"
                SELECT
                    s.sale_id      AS SaleId,
                    s.referencia   AS Referencia,
                    s.total_amount AS TotalAmount,
                    s.status       AS Status,
                    s.sale_date    AS SaleDate,
                    e.employee_id  AS EmployeeId,
                    e.name         AS Name
                FROM sale s
                LEFT JOIN employee e ON e.employee_id = s.employee_id
                WHERE s.caixa_id = @CaixaId
                ORDER BY s.sale_date ASC;
            ";

            return await _db.QueryAsync<Sale, Employee, Sale>(
                sql,
                (sale, employee) =>
                {
                    sale.Employee = employee;
                    return sale;
                },
                new { CaixaId = caixaId },
                splitOn: "EmployeeId"
            );
        }

        public async Task<IEnumerable<MovimentacaoCaixa>> GetMovimentacoesByCaixaAsync(Guid caixaId)
        {
            var sql = @"
                SELECT
                    movimentacao_caixa_id AS MovimentacaoCaixaId,
                    caixa_id              AS CaixaId,
                    tipo                  AS Tipo,
                    descricao             AS Descricao,
                    valor                 AS Valor,
                    created_at            AS CreatedAt
                FROM movimentacao_caixa
                WHERE caixa_id = @CaixaId
                ORDER BY created_at ASC;
            ";

            return await _db.QueryAsync<MovimentacaoCaixa>(sql, new { CaixaId = caixaId });
        }

        public async Task<decimal> GetTotalDinheiroLiquidoByCaixaAsync(Guid caixaId)
        {
            // Só dinheiro vai para a gaveta. O troco sai da gaveta, então é descontado.
            var sql = @"
                SELECT
                    COALESCE((
                        SELECT SUM(sp.amount)
                        FROM sale_payment sp
                        JOIN sale s            ON s.sale_id = sp.sale_id
                        JOIN payment_method pm ON pm.payment_method_id = sp.payment_method_id
                        WHERE s.caixa_id = @CaixaId
                          AND s.status = @Finalizada
                          AND pm.type = @Dinheiro
                    ), 0)
                    -
                    COALESCE((
                        SELECT SUM(s.troco)
                        FROM sale s
                        WHERE s.caixa_id = @CaixaId
                          AND s.status = @Finalizada
                    ), 0);
            ";

            return await _db.ExecuteScalarAsync<decimal>(sql, new
            {
                CaixaId = caixaId,
                Finalizada = SaleStatus.Finalizada,
                Dinheiro = PaymentMethodType.Cash
            });
        }

        public async Task<IEnumerable<CaixaTotalFormaPagamento>> GetTotaisPorFormaPagamentoAsync(Guid caixaId)
        {
            var sql = @"
                SELECT
                    pm.payment_method_id      AS PaymentMethodId,
                    pm.name                   AS Name,
                    pm.type                   AS Type,
                    SUM(sp.amount)            AS Total,
                    COUNT(DISTINCT s.sale_id) AS Quantidade
                FROM sale_payment sp
                JOIN sale s            ON s.sale_id = sp.sale_id
                JOIN payment_method pm ON pm.payment_method_id = sp.payment_method_id
                WHERE s.caixa_id = @CaixaId
                  AND s.status = @Finalizada
                GROUP BY pm.payment_method_id, pm.name, pm.type, pm.sort_order
                ORDER BY pm.sort_order, pm.name;
            ";

            return await _db.QueryAsync<CaixaTotalFormaPagamento>(sql, new { CaixaId = caixaId, Finalizada = SaleStatus.Finalizada });
        }
    }
}
