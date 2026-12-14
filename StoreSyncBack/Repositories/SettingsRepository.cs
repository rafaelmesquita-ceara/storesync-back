using System.Data;
using Dapper;
using SharedModels.Interfaces;

namespace StoreSyncBack.Repositories
{
    public class SettingsRepository : ISettingsRepository
    {
        private readonly IDbConnection _db;

        public SettingsRepository(IDbConnection db)
        {
            _db = db;
        }

        private sealed class Linha
        {
            public string Key { get; set; } = string.Empty;
            public string Value { get; set; } = string.Empty;
        }

        public async Task<Dictionary<string, string>> GetAllAsync()
        {
            var linhas = await _db.QueryAsync<Linha>(@"SELECT key AS Key, value AS Value FROM app_setting;");
            return linhas.ToDictionary(l => l.Key, l => l.Value);
        }

        public async Task SetAsync(string key, string? value)
        {
            if (value == null)
            {
                await _db.ExecuteAsync("DELETE FROM app_setting WHERE key = @Key;", new { Key = key });
                return;
            }

            await _db.ExecuteAsync(@"
                INSERT INTO app_setting (key, value, updated_at) VALUES (@Key, @Value, @Agora)
                ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = EXCLUDED.updated_at;",
                new { Key = key, Value = value, Agora = SharedModels.BrazilDateTime.Now });
        }
    }
}
