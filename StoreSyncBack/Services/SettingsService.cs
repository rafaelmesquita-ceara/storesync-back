using System.Globalization;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Options;
using SharedModels;
using SharedModels.Interfaces;

namespace StoreSyncBack.Services
{
    /// <summary>
    /// Configurações da loja (tabela app_setting): meta diária e estoque baixo padrão.
    /// Sem valor gravado, o estoque baixo vem de "Estoque:LimiteBaixo" no appsettings (padrão 3).
    /// </summary>
    public class SettingsService : ISettingsService
    {
        public const string ChaveMeta = "meta_diaria_loja";
        public const string ChaveLimite = "estoque_limite_baixo";
        private const string ChaveCache = "store_settings";
        private const int LimiteMaximo = 100_000;
        private static readonly TimeSpan Validade = TimeSpan.FromMinutes(1);

        private readonly ISettingsRepository _repo;
        private readonly IMemoryCache _cache;
        private readonly int _limitePadrao;

        public SettingsService(ISettingsRepository repo, IMemoryCache cache, IOptions<EstoqueSettings>? estoque = null)
        {
            _repo = repo;
            _cache = cache;
            _limitePadrao = Math.Max(0, estoque?.Value?.LimiteBaixo ?? 3);
        }

        public async Task<StoreSettings> GetAsync()
        {
            if (_cache.TryGetValue(ChaveCache, out StoreSettings? emCache) && emCache != null)
                return Copia(emCache);

            var valores = await _repo.GetAllAsync();
            var s = new StoreSettings
            {
                MetaDiariaLoja = valores.TryGetValue(ChaveMeta, out var meta)
                                 && decimal.TryParse(meta, NumberStyles.Number, CultureInfo.InvariantCulture, out var m) ? m : null,
                EstoqueLimiteBaixo = valores.TryGetValue(ChaveLimite, out var lim)
                                     && int.TryParse(lim, NumberStyles.Integer, CultureInfo.InvariantCulture, out var l) ? l : _limitePadrao
            };

            _cache.Set(ChaveCache, s, Validade);
            return Copia(s);
        }

        public async Task<int> GetLimiteBaixoAsync() => (await GetAsync()).EstoqueLimiteBaixo;

        public async Task<StoreSettings> UpdateAsync(StoreSettings settings)
        {
            if (settings == null)
                throw new ArgumentException("Informe as configurações.", "settings");
            if (settings.MetaDiariaLoja < 0)
                throw new ArgumentException("A meta diária não pode ser negativa.", "metaDiariaLoja");
            if (settings.EstoqueLimiteBaixo is < 0 or > LimiteMaximo)
                throw new ArgumentException($"O estoque baixo padrão deve ficar entre 0 e 100.000.", "estoqueLimiteBaixo");

            // Meta zero ou vazia = sem meta.
            var meta = settings.MetaDiariaLoja is > 0 ? Math.Round(settings.MetaDiariaLoja.Value, 2) : (decimal?)null;
            await _repo.SetAsync(ChaveMeta, meta?.ToString("0.00", CultureInfo.InvariantCulture));
            await _repo.SetAsync(ChaveLimite, settings.EstoqueLimiteBaixo.ToString(CultureInfo.InvariantCulture));
            _cache.Remove(ChaveCache);

            return new StoreSettings { MetaDiariaLoja = meta, EstoqueLimiteBaixo = settings.EstoqueLimiteBaixo };
        }

        private static StoreSettings Copia(StoreSettings s) =>
            new() { MetaDiariaLoja = s.MetaDiariaLoja, EstoqueLimiteBaixo = s.EstoqueLimiteBaixo };
    }
}
