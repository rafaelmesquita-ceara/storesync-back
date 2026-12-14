namespace SharedModels.Interfaces;

public interface IEmployeeRepository
{
    Task<DuplicateCheck> FindDuplicateCpfAsync(string digits, Guid? excludeId);
    Task<EmployeeDependencies> GetDependenciesAsync(Guid employeeId);
    Task<PaginatedResult<Employee>> SearchEmployeesAsync(EmployeeFilter filter, int limit, int offset);
    Task<PaginatedResult<Employee>> GetAllEmployeesAsync(int limit = 50, int offset = 0);
    Task<Employee?> GetEmployeeByIdAsync(Guid employeeId);
    Task<int> CreateEmployeeAsync(Employee employee);
    Task<int> UpdateEmployeeAsync(Employee employee);
    Task<int> DeleteEmployeeAsync(Guid employeeId);
}

public interface IEmployeeService
{
    Task<PaginatedResult<Employee>> GetAllEmployeesAsync(int limit = 50, int offset = 0);
    Task<Employee?> GetEmployeeByIdAsync(Guid employeeId);
    Task<int> CreateEmployeeAsync(Employee employee);
    Task<int> UpdateEmployeeAsync(Employee employee);
    Task<int> DeleteEmployeeAsync(Guid employeeId);
}

