import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_error.dart';
import '../../core/providers.dart';
import '../../theme/ss_theme.dart';
import '../../ui/ui.dart';

/// Regras da senha (espelham `SenhaPolitica` do backend).
class RegrasSenha {
  const RegrasSenha(this.atual, this.nova);
  final String atual;
  final String nova;

  bool get tamanho => nova.length >= 8;
  bool get letrasENumeros => nova.contains(RegExp(r'[A-Za-zÀ-ÿ]')) && nova.contains(RegExp(r'\d'));
  bool get diferente => nova.isNotEmpty && nova != atual;
  bool get ok => tamanho && letrasENumeros && diferente;

  /// 0 a 4: as três regras + um bônus (12 ou mais, ou maiúscula/símbolo junto).
  int get forca {
    if (nova.isEmpty) return 0;
    final bonus = nova.length >= 12 || (nova.contains(RegExp(r'[A-Z]')) && nova.contains(RegExp(r'[^A-Za-z0-9]')));
    return [tamanho, letrasENumeros, diferente, ok && bonus].where((b) => b).length;
  }
}

/// Alterar a própria senha (`Senha`): atual, nova com regras ao vivo, repetir.
class SenhaPage extends ConsumerStatefulWidget {
  const SenhaPage({super.key});

  @override
  ConsumerState<SenhaPage> createState() => _SenhaPageState();
}

class _SenhaPageState extends ConsumerState<SenhaPage> {
  final _atual = TextEditingController();
  final _nova = TextEditingController();
  final _repetir = TextEditingController();
  bool _ver = false;
  bool _salvando = false;
  String? _erroAtual;
  String? _erroNova;
  String? _erroRepetir;

  @override
  void dispose() {
    _atual.dispose();
    _nova.dispose();
    _repetir.dispose();
    super.dispose();
  }

  RegrasSenha get _regras => RegrasSenha(_atual.text, _nova.text);
  bool get _iguais => _repetir.text == _nova.text;
  bool get _pronto => _atual.text.isNotEmpty && _regras.ok && _iguais && !_salvando;

  Future<void> _salvar() async {
    setState(() {
      _salvando = true;
      _erroAtual = _erroNova = _erroRepetir = null;
    });
    try {
      await ref.read(apiClientProvider).post('/api/users/change-password', data: {
        'oldPassword': _atual.text,
        'newPassword': _nova.text,
        'confirmPassword': _repetir.text,
      });
      if (!mounted) return;
      showSsToast(context, 'Senha alterada.');
      context.pop();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        switch (e.field) {
          case 'oldPassword':
            _erroAtual = 'Senha atual incorreta.';
          case 'newPassword':
            _erroNova = e.message;
          case 'confirmPassword':
            _erroRepetir = e.message;
          default:
            showSsToast(context, e.message, tone: SsToastTone.error);
        }
      });
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final r = _regras;
    final olho = SsIconButton(
      icon: _ver ? SsIcons.olhoFechado : SsIcons.olho,
      label: _ver ? 'Esconder senhas' : 'Mostrar senhas',
      plain: true,
      size: 40,
      onPressed: () => setState(() => _ver = !_ver),
    );
    final corForca = switch (r.forca) { <= 1 => c.danger, 2 => c.warning, _ => c.success };

    Widget regra(bool ok, String texto) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              SizedBox(
                width: 20,
                child: ok ? SsIcon(SsIcons.check, size: 18, color: c.success, strokeWidth: 2) : Text('•', style: t.bodyLarge?.copyWith(color: c.textMuted)),
              ),
              const SizedBox(width: SsSpacing.xs),
              Text(texto, style: t.bodyMedium?.copyWith(color: ok ? c.success : c.textMuted)),
            ],
          ),
        );

    return Scaffold(
      appBar: const SsTopBar(title: 'Alterar minha senha'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(SsSpacing.lg, SsSpacing.xs, SsSpacing.lg, SsSpacing.xl),
        children: [
          SsTextField(
            key: const Key('senha-atual'),
            label: 'Senha atual',
            controller: _atual,
            obscureText: !_ver,
            errorText: _erroAtual,
            suffix: olho,
            autofillHints: const [AutofillHints.password],
            onChanged: (_) => setState(() => _erroAtual = null),
          ),
          const SizedBox(height: SsSpacing.md),
          Divider(height: 1, color: c.border),
          const SizedBox(height: SsSpacing.md),
          SsTextField(
            key: const Key('senha-nova'),
            label: 'Nova senha',
            controller: _nova,
            obscureText: !_ver,
            errorText: _erroNova,
            autofillHints: const [AutofillHints.newPassword],
            onChanged: (_) => setState(() => _erroNova = null),
          ),
          const SizedBox(height: SsSpacing.sm),
          Semantics(
            label: 'Força da senha: ${r.forca} de 4',
            child: Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: AnimatedContainer(
                      duration: SsMotion.base,
                      height: 4,
                      decoration: BoxDecoration(
                        color: i < r.forca ? corForca : c.surfaceRaised,
                        borderRadius: BorderRadius.circular(SsRadii.pill),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          regra(r.tamanho, 'Pelo menos 8 caracteres'),
          regra(r.letrasENumeros, 'Letras e números'),
          regra(r.diferente, 'Diferente da senha atual'),
          const SizedBox(height: SsSpacing.md),
          SsTextField(
            key: const Key('senha-repetir'),
            label: 'Repetir nova senha',
            controller: _repetir,
            obscureText: !_ver,
            errorText: _erroRepetir ?? (_repetir.text.isNotEmpty && !_iguais ? 'As senhas não são iguais.' : null),
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() => _erroRepetir = null),
            onSubmitted: (_) => _pronto ? _salvar() : null,
          ),
        ],
      ),
      bottomNavigationBar: SsActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SsButton.primary(label: 'Salvar nova senha', loading: _salvando, onPressed: _pronto ? _salvar : null),
            const SizedBox(height: SsSpacing.xs),
            Text('Você continua conectado neste aparelho.', style: t.bodySmall?.copyWith(color: c.textMuted)),
          ],
        ),
      ),
    );
  }
}
