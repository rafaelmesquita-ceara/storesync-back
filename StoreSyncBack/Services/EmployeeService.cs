using SharedModels;
using SharedModels.Interfaces;
using StoreSyncBack.Errors;

namespace StoreSyncBack.Services
{
    public class EmployeeService : IEmployeeService, IEmployeeQueryService
    {
        private readonly IEmployeeRepository _repo;

        public EmployeeService(IEmployeeRepository repo)
        {
            _repo = repo;
        }

        public Task<PaginatedResult<Employee>> GetAllEmployeesAsync(int limit = 50, int offset = 0)
        {
            return _repo.GetAllEmployeesAsync(limit, offset);
        }

        public Task<PaginatedResult<Employee>> SearchEmployeesAsync(EmployeeFilter filter, int limit = 50, int offset = 0)
        {
            filter.Search = FiltroValidacao.Busca(filter.Search);
            return _repo.SearchEmployeesAsync(filter, limit, offset);
        }

        public Task<Employee?> GetEmployeeByIdAsync(Guid employeeId)
        {
            return _repo.GetEmployeeByIdAsync(employeeId);
        }

        public async Task<int> CreateEmployeeAsync(Employee employee)
        {
            if (employee == null)
                throw new ArgumentNullException(nameof(employee));

            if (string.IsNullOrWhiteSpace(employee.Name))
                throw new ArgumentException("Name é obrigatório.", nameof(employee.Name));

            // CPF: validação básica (só check null/empty). Se quiser validação mais forte, implemente algoritmo.
            if (string.IsNullOrWhiteSpace(employee.Cpf))
                throw new ArgumentException("Cpf é obrigatório.", nameof(employee.Cpf));

            if (employee.CommissionRate < 0)
                throw new ArgumentException("CommissionRate não pode ser negativo.", nameof(employee.CommissionRate));

            if (employee.DailyGoal < 0)
                throw new ArgumentException("A meta diária não pode ser negativa.", "dailyGoal");

            await GarantirCpfUnicoAsync(employee, null);

            if (employee.EmployeeId == Guid.Empty)
                employee.EmployeeId = Guid.NewGuid();

            if (employee.CreatedAt == default)
                employee.CreatedAt = BrazilDateTime.Now;

            return await _repo.CreateEmployeeAsync(employee);
        }

        public async Task<int> UpdateEmployeeAsync(Employee employee)
        {
            if (employee == null)
                throw new ArgumentNullException(nameof(employee));

            if (employee.EmployeeId == Guid.Empty)
                throw new ArgumentException("EmployeeId inválido.", nameof(employee.EmployeeId));

            if (string.IsNullOrWhiteSpace(employee.Name))
                throw new ArgumentException("Name é obrigatório.", nameof(employee.Name));

            if (employee.CommissionRate < 0)
                throw new ArgumentException("CommissionRate não pode ser negativo.", nameof(employee.CommissionRate));

            if (employee.DailyGoal < 0)
                throw new ArgumentException("A meta diária não pode ser negativa.", "dailyGoal");

            await GarantirCpfUnicoAsync(employee, employee.EmployeeId);

            return await _repo.UpdateEmployeeAsync(employee);
        }

        /// <summary>
        /// Funcionário com vendas ou comissões não é excluído (histórico). Para tirar o acesso, o app
        /// oferece cuidar do usuário vinculado (userId/userLogin nas extensões do erro).
        /// </summary>
        public async Task<int> DeleteEmployeeAsync(Guid employeeId)
        {
            if (employeeId == Guid.Empty)
                throw new ArgumentException("EmployeeId inválido.", nameof(employeeId));

            var dependencias = await _repo.GetDependenciesAsync(employeeId);
            if (dependencias != null && (dependencias.SalesCount > 0 || dependencias.CommissionsCount > 0))
            {
                var nome = (await _repo.GetEmployeeByIdAsync(employeeId))?.Name ?? "este funcionário";
                var acesso = dependencias.UserId.HasValue
                    ? " Para tirar o acesso, desvincule ou exclua o usuário."
                    : string.Empty;

                var erro = dependencias.SalesCount > 0
                    ? new BusinessException("employee_has_sales",
                        $"Não dá para excluir {nome}: tem {dependencias.SalesCount} vendas registradas, e funcionários com vendas não podem ser excluídos.{acesso}")
                    : new BusinessException("employee_has_commissions",
                        $"Não dá para excluir {nome}: tem {dependencias.CommissionsCount} comissões registradas.{acesso}");

                throw erro
                    .With("salesCount", dependencias.SalesCount)
                    .With("commissionsCount", dependencias.CommissionsCount)
                    .With("userId", dependencias.UserId)
                    .With("userLogin", dependencias.UserLogin);
            }

            return await _repo.DeleteEmployeeAsync(employeeId);
        }

        private async Task GarantirCpfUnicoAsync(Employee employee, Guid? employeeId)
        {
            var cpf = Duplicidade.Digitos(employee.Cpf);
            if (cpf == null) return;

            var existente = await _repo.FindDuplicateCpfAsync(cpf, employeeId);
            if (existente is { Exists: true })
                Duplicidade.Garantir(existente, "cpf", $"Este CPF já é de {existente.Name}.");
        }
    }
}
