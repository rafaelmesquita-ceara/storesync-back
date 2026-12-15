// Leitura tolerante do JSON da API (números chegam como int ou double).

double? dbl(Object? v) => switch (v) {
      final num n => n.toDouble(),
      final String s => double.tryParse(s),
      _ => null,
    };

double dbl0(Object? v) => dbl(v) ?? 0;

int int0(Object? v) => switch (v) {
      final num n => n.toInt(),
      final String s => int.tryParse(s) ?? 0,
      _ => 0,
    };

/// Datas do backend vêm sem fuso (horário de São Paulo): lidas como locais.
DateTime? dataHora(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

List<Map<String, Object?>> lista(Object? v) => v is List ? v.whereType<Map<String, Object?>>().toList() : const [];
