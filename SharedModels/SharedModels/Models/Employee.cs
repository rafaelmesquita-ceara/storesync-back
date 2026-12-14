namespace SharedModels;
public class Employee
{
    public Guid EmployeeId { get; set; }
    public string? Name { get; set; }
    public string? Cpf { get; set; }
    public string? Role { get; set; }
    public decimal CommissionRate { get; set; }
    /// <summary>Meta de vendas por dia (R$); nula = sem meta.</summary>
    public decimal? DailyGoal { get; set; }
    public DateTime CreatedAt { get; set; }
}