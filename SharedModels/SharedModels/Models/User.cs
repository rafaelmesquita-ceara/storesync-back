namespace SharedModels;
using FluentValidation;

public class User
{
    public Guid UserId { get; set; }
    public string? Login { get; set; }
    public string? Password { get; set; }
    /// <summary>Opcional: o usuário pode existir sem funcionário vinculado.</summary>
    public Guid? EmployeeId { get; set; }
    public Employee? Employee { get; set; }

    /// <summary>Perfil de acesso (admin, gerente, vendedor). Vazio na criação → gerente; vazio na edição → mantém.</summary>
    public string? ProfileId { get; set; }
    public string? ProfileName { get; set; }
    /// <summary>Vazio na criação → ativo; vazio na edição → mantém. Inativo não entra.</summary>
    public bool? Active { get; set; }
    /// <summary>Só em /me: módulo → nível (0 Nada, 1 Ver, 2 Tudo).</summary>
    public Dictionary<string, int>? Permissions { get; set; }
    public string? Token { get; set; }

    // Preenchidos só no login/refresh: sessão longa do app (o desktop pode ignorar).
    public string? RefreshToken { get; set; }
    public DateTime? RefreshTokenExpiresAt { get; set; }
}

public class UserChangePasswordDto
{
    public Guid UserId { get; set; }
    public string? OldPassword { get; set; }
    public string? NewPassword { get; set; }
    public string? ConfirmPassword { get; set; }
}

public class UserLoginDto
{
    public string? Login { get; set; }
    public string? Password { get; set; }
}

public class UserChangePasswordDtoValidator : AbstractValidator<UserChangePasswordDto>
{
    public UserChangePasswordDtoValidator()
    {
        RuleFor(dto => dto.UserId)
            .NotEmpty().WithMessage("O campo [ID] é obrigatório.");

        RuleFor(dto => dto.OldPassword)
            .NotEmpty().WithMessage("O campo [Senha] é obrigatório.");

        RuleFor(dto => dto.NewPassword)
            .NotEmpty().WithMessage("O campo [Nova Senha] é obrigatório.")
            .Must(s => SenhaPolitica.Validar(s) == null)
            .WithMessage(dto => SenhaPolitica.Validar(dto.NewPassword) ?? string.Empty)
            .NotEqual(dto => dto.OldPassword).WithMessage("A nova senha deve ser diferente da atual.");

        RuleFor(dto => dto.ConfirmPassword)
            .NotEmpty().WithMessage("O campo [Confirmação da Senha] é obrigatório")
            .Equal(dto => dto.NewPassword).WithMessage("A senha e a confirmação da senha devem ser iguais.");
    }
}

public class UserLoginDtoValidator : AbstractValidator<UserLoginDto>
{
    public UserLoginDtoValidator()
    {
        RuleFor(dto => dto.Login)
            .NotEmpty().WithMessage("O campo [Login] é obrigatório.");

        RuleFor(dto => dto.Password)
            .NotEmpty().WithMessage("O campo [Senha] é obrigatório.");
    }
}