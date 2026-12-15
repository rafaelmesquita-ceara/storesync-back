import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/health.dart';
import '../../core/auth/session.dart';
import '../../core/prefs/app_prefs.dart';
import '../../core/providers.dart';
import '../../theme/ss_theme.dart';
import '../../ui/ui.dart';

enum _Status { parado, testando, ok, falhou }

/// Endereço da API + "Testar conexão". Ao conectar, salva o endereço.
///
/// Trocar de servidor com sessão aberta encerra a sessão (os tokens são do outro servidor).
class ServidorForm extends ConsumerStatefulWidget {
  const ServidorForm({super.key, this.onSalvo});

  /// Chamado depois de salvar um endereço que respondeu.
  final VoidCallback? onSalvo;

  @override
  ConsumerState<ServidorForm> createState() => _ServidorFormState();
}

class _ServidorFormState extends ConsumerState<ServidorForm> {
  late final TextEditingController _url = TextEditingController(text: ref.read(apiUrlProvider));
  _Status _status = _Status.parado;

  @override
  void initState() {
    super.initState();
    // Mostra de cara se o endereço atual responde.
    WidgetsBinding.instance.addPostFrameCallback((_) => _testar(salvar: false));
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _testar({bool salvar = true}) async {
    setState(() => _status = _Status.testando);
    final ok = await testarServidor(_url.text, adapter: ref.read(httpAdapterProvider));
    if (!mounted) return;
    setState(() => _status = ok ? _Status.ok : _Status.falhou);
    if (!ok || !salvar) return;

    final novo = AppPrefs.normalizarUrl(_url.text);
    final atual = ref.read(apiUrlProvider);
    if (novo == null || novo == atual) return;
    final logado = ref.read(sessaoProvider) is SessaoAtiva;
    if (logado) {
      final trocar = await showSsConfirm(
        context,
        title: 'Trocar de servidor?',
        message: 'Sua sessão neste aparelho termina e você entra de novo no servidor novo.',
        confirmLabel: 'Trocar e sair',
      );
      if (!trocar || !mounted) return;
      await ref.read(sessaoProvider.notifier).sair();
    }
    await ref.read(apiUrlProvider.notifier).set(novo);
    _url.text = ref.read(apiUrlProvider);
    widget.onSalvo?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final (cor, texto) = switch (_status) {
      _Status.parado => (c.textMuted, ''),
      _Status.testando => (c.textMuted, 'Testando…'),
      _Status.ok => (c.success, 'Conectado'),
      _Status.falhou => (c.danger, 'Sem conexão'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SsTextField(
          key: const Key('servidor-url'),
          label: 'Endereço da API',
          controller: _url,
          hint: 'http://192.168.0.10:5269',
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() => _status = _Status.parado),
          onSubmitted: (_) => _testar(),
        ),
        const SizedBox(height: SsSpacing.sm),
        Row(
          children: [
            if (texto.isNotEmpty) ...[
              Container(width: 8, height: 8, decoration: BoxDecoration(color: cor, shape: BoxShape.circle)),
              const SizedBox(width: SsSpacing.xs),
              Expanded(child: Text(texto, style: t.bodyMedium?.copyWith(color: cor))),
            ] else
              const Spacer(),
            SsButton.secondary(
              label: 'Testar conexão',
              expand: false,
              height: 44,
              loading: _status == _Status.testando,
              onPressed: _status == _Status.testando ? null : _testar,
            ),
          ],
        ),
      ],
    );
  }
}
