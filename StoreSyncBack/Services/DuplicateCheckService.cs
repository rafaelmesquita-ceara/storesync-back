using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Services
{
    /// <summary>"Já existe?" para os formulários checarem enquanto a pessoa digita (mesma regra do salvar).</summary>
    public class DuplicateCheckService : IDuplicateCheckService
    {
        private readonly IProductRepository _productRepo;
        private readonly ICategoryRepository _categoryRepo;
        private readonly IClientRepository _clientRepo;
        private readonly IEmployeeRepository _employeeRepo;
        private readonly IUserRepository _userRepo;

        public DuplicateCheckService(IProductRepository productRepo, ICategoryRepository categoryRepo,
            IClientRepository clientRepo, IEmployeeRepository employeeRepo, IUserRepository userRepo)
        {
            _productRepo = productRepo;
            _categoryRepo = categoryRepo;
            _clientRepo = clientRepo;
            _employeeRepo = employeeRepo;
            _userRepo = userRepo;
        }

        public Task<DuplicateCheck> CheckProductReferenceAsync(string? reference, Guid? excludeId) =>
            Consultar(Duplicidade.Texto(reference), v => _productRepo.FindDuplicateReferenceAsync(v, excludeId));

        public Task<DuplicateCheck> CheckCategoryNameAsync(string? name, Guid? excludeId) =>
            Consultar(Duplicidade.Minusculo(name), v => _categoryRepo.FindDuplicateNameAsync(v, excludeId));

        public Task<DuplicateCheck> CheckClientDocumentAsync(string? cpfCnpj, Guid? excludeId) =>
            Consultar(Duplicidade.Digitos(cpfCnpj), v => _clientRepo.FindDuplicateDocumentAsync(v, excludeId));

        public Task<DuplicateCheck> CheckClientEmailAsync(string? email, Guid? excludeId) =>
            Consultar(Duplicidade.Minusculo(email), v => _clientRepo.FindDuplicateEmailAsync(v, excludeId));

        public Task<DuplicateCheck> CheckEmployeeCpfAsync(string? cpf, Guid? excludeId) =>
            Consultar(Duplicidade.Digitos(cpf), v => _employeeRepo.FindDuplicateCpfAsync(v, excludeId));

        public Task<DuplicateCheck> CheckUserLoginAsync(string? login, Guid? excludeId) =>
            Consultar(Duplicidade.Minusculo(login), v => _userRepo.FindDuplicateLoginAsync(v, excludeId));

        private static async Task<DuplicateCheck> Consultar(string? valor, Func<string, Task<DuplicateCheck>> buscar)
        {
            if (valor == null) return DuplicateCheck.None;
            return await buscar(valor) ?? DuplicateCheck.None;
        }
    }
}
