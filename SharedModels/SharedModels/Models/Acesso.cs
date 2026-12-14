namespace SharedModels;

/// <summary>Módulos do app que recebem permissão por perfil (tela "Perfis" do design).</summary>
public static class AccessModules
{
    public const string Vendas = "vendas";
    public const string Caixa = "caixa";
    public const string Financeiro = "financeiro";
    public const string Cadastros = "cadastros";
    public const string Comissoes = "comissoes";
    public const string Dashboards = "dashboards";
    public const string Usuarios = "usuarios";

    public static readonly string[] Todos = { Vendas, Caixa, Financeiro, Cadastros, Comissoes, Dashboards, Usuarios };

    public static string Nome(string modulo) => modulo switch
    {
        Vendas => "Vendas e PDV",
        Caixa => "Caixa",
        Financeiro => "Financeiro",
        Cadastros => "Cadastros",
        Comissoes => "Comissões",
        Dashboards => "Dashboards",
        Usuarios => "Usuários e perfis",
        _ => modulo
    };
}

/// <summary>Nada (0), Ver (1) ou Tudo (2).</summary>
public static class AccessLevel
{
    public const int Nada = 0;
    public const int Ver = 1;
    public const int Tudo = 2;
}

public static class AccessProfiles
{
    /// <summary>Dono: tudo, fixo, único que gerencia usuários e perfis.</summary>
    public const string Admin = "admin";
    public const string Gerente = "gerente";
    public const string Vendedor = "vendedor";
}

public class AccessProfile
{
    public string ProfileId { get; set; } = string.Empty;
    public string Name { get; set; } = string.Empty;
    public string? Description { get; set; }
    /// <summary>Perfil fixo (admin): permissões não podem ser alteradas.</summary>
    public bool Fixed { get; set; }
    public int SortOrder { get; set; }
    /// <summary>Módulo → nível (0 Nada, 1 Ver, 2 Tudo). Sempre traz todos os módulos.</summary>
    public Dictionary<string, int> Permissions { get; set; } = new();
}

public class AccessProfileUpdate
{
    public Dictionary<string, int>? Permissions { get; set; }
}

/// <summary>Acesso efetivo do usuário logado: o que o app usa para montar menu, barra e cadeados.</summary>
public class UserAccess
{
    public Guid UserId { get; set; }
    public bool Active { get; set; }
    public string ProfileId { get; set; } = string.Empty;
    public string ProfileName { get; set; } = string.Empty;
    public Dictionary<string, int> Permissions { get; set; } = new();

    public int Nivel(string modulo) => Permissions.TryGetValue(modulo, out var n) ? n : AccessLevel.Nada;
    public bool IsAdmin => ProfileId == AccessProfiles.Admin;
}

public class ResetPasswordRequest
{
    public string? NewPassword { get; set; }
}

/// <summary>Política de senha (A4): 8 ou mais caracteres, com letras e números.</summary>
public static class SenhaPolitica
{
    public const int TamanhoMinimo = 8;

    /// <summary>Mensagem do problema, ou null se a senha atende à política.</summary>
    public static string? Validar(string? senha)
    {
        if (string.IsNullOrEmpty(senha))
            return "Informe a senha.";
        if (senha.Length < TamanhoMinimo)
            return $"A senha deve ter {TamanhoMinimo} caracteres ou mais.";
        if (!senha.Any(char.IsLetter) || !senha.Any(char.IsDigit))
            return "A senha deve ter letras e números.";
        return null;
    }
}

/// <summary>Configurações da loja (só o Dono altera).</summary>
public class StoreSettings
{
    /// <summary>Meta de vendas da loja por dia (R$); nula = sem meta.</summary>
    public decimal? MetaDiariaLoja { get; set; }
    /// <summary>Estoque baixo padrão: de 1 até este valor, para produtos sem mínimo próprio.</summary>
    public int EstoqueLimiteBaixo { get; set; }
}
