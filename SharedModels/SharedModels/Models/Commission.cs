namespace SharedModels;

public class Commission
{
    public Guid? CommissionId { get; set; }
    public Guid EmployeeId { get; set; }
    public Employee? Employee { get; set; }
    public DateTime StartDate { get; set; }
    public DateTime EndDate { get; set; }
    /// <summary>Vazia na criação → gerada pelo banco em sequência (00034).</summary>
    public string? Reference { get; set; }
    public string? Observation { get; set; }
    public decimal CommissionRate { get; set; }
    public decimal TotalSales { get; set; }
    public decimal CommissionValue { get; set; }
    public DateTime CreatedAt { get; set; }
}
