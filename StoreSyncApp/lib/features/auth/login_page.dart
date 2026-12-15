import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_error.dart';
import '../../core/api/health.dart';
import '../../core/auth/session.dart';
import '../../core/providers.dart';
import '../../theme/ss_theme.dart';
import '../../ui/ui.dart';
import '../config/servidor_form.dart';

/// Login (`A-Login`): marca, usuário, senha, lembrar acesso, servidor no rodapé.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  late final TextEditingController _usuario = TextEditingController(text: ref.read(prefsProvider).ultimoLogin ?? '');
  final TextEditingController _senha = TextEditingController();
  final FocusNode _focoSenha = FocusNode();
  late bool _lembrar = ref.read(prefsProvider).lembrarAcesso;
  bool _verSenha = false;
  bool _entrando = false;
  String? _erroSenha;
  String? _erroGeral;
  bool _erroDeRede = false;

  @override
  void dispose() {
    _usuario.dispose();
    _senha.dispose();
    _focoSenha.dispose();
    super.dispose();
  }

  bool get _pronto => _usuario.text.trim().isNotEmpty && _senha.text.isNotEmpty && !_entrando;

  Future<void> _entrar() async {
    if (!_pronto) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _entrando = true;
      _erroSenha = null;
      _erroGeral = null;
      _erroDeRede = false;
    });
    try {
      await ref.read(sessaoProvider.notifier).entrar(_usuario.text, _senha.text, lembrar: _lembrar);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.status == 401) {
          _erroSenha = 'Usuário ou senha inválidos.';
        } else if (e.isNetwork) {
          _erroDeRede = true;
          _erroGeral = 'Não foi possível falar com o servidor. Confira a internet ou o endereço do servidor.';
        } else {
          _erroGeral = e.message;
        }
      });
    } finally {
      if (mounted) setState(() => _entrando = false);
    }
  }

  void _alterarServidor() {
    showSsSheet<void>(
      context,
      title: 'Servidor',
      builder: (ctx) => Padding(
        padding: const EdgeInsets.only(bottom: SsSpacing.md),
        child: ServidorForm(onSalvo: () {
          ref.invalidate(servidorOnlineProvider);
          Navigator.of(ctx).pop();
          setState(() {
            _erroGeral = null;
            _erroDeRede = false;
          });
        }),
      ),
    );
  }

  void _esqueci() {
    showSsBlocked(
      context,
      title: 'Esqueceu a senha?',
      message: 'Peça ao dono da loja para redefinir sua senha em Menu › Usuários e perfis. '
          'Depois, entre com a senha nova.',
      icon: SsIcons.cadeado,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final sessao = ref.watch(sessaoProvider);
    final aviso = sessao is SemSessao ? sessao.aviso : null;

    return Scaffold(
      body: Stack(
        children: [
          Positioned(top: -120, right: -140, child: _Arcos(cor: c.border)),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: SsSpacing.xl),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: SsSpacing.x4 + SsSpacing.sm),
                        Align(alignment: Alignment.centerLeft, child: SsLogo(size: 44, color: c.accent)),
                        const SizedBox(height: SsSpacing.xl),
                        Text('StoreSync', style: SsTypography.brandWordmark(c.textPrimary).copyWith(fontSize: 44, height: 1.1)),
                        const SizedBox(height: SsSpacing.xs),
                        Text(
                          'Sua loja inteira no bolso: vendas, caixa, estoque e financeiro.',
                          style: t.bodyLarge?.copyWith(color: c.textSecondary, height: 1.45),
                        ),
                        const Spacer(),
                        const SizedBox(height: SsSpacing.xl),
                        if (aviso != null) ...[
                          _Aviso(texto: aviso),
                          const SizedBox(height: SsSpacing.md),
                        ],
                        AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SsTextField(
                                key: const Key('login-usuario'),
                                label: 'Usuário',
                                controller: _usuario,
                                prefix: SsIcon(SsIcons.usuario, size: 20, color: c.textMuted),
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.username],
                                onChanged: (_) => setState(() {}),
                                onSubmitted: (_) => _focoSenha.requestFocus(),
                              ),
                              const SizedBox(height: SsSpacing.md),
                              SsTextField(
                                key: const Key('login-senha'),
                                label: 'Senha',
                                controller: _senha,
                                focusNode: _focoSenha,
                                obscureText: !_verSenha,
                                errorText: _erroSenha,
                                prefix: SsIcon(SsIcons.cadeado, size: 20, color: c.textMuted),
                                suffix: SsIconButton(
                                  icon: _verSenha ? SsIcons.olhoFechado : SsIcons.olho,
                                  label: _verSenha ? 'Esconder senha' : 'Mostrar senha',
                                  plain: true,
                                  size: 40,
                                  onPressed: () => setState(() => _verSenha = !_verSenha),
                                ),
                                textInputAction: TextInputAction.go,
                                autofillHints: const [AutofillHints.password],
                                onChanged: (_) => setState(() => _erroSenha = null),
                                onSubmitted: (_) => _entrar(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: SsSpacing.md),
                        Row(
                          children: [
                            _Lembrar(valor: _lembrar, onChanged: (v) => setState(() => _lembrar = v)),
                            const Spacer(),
                            TextButton(
                              onPressed: _esqueci,
                              style: TextButton.styleFrom(foregroundColor: c.accent, padding: const EdgeInsets.symmetric(horizontal: 4)),
                              child: const Text('Esqueci a senha'),
                            ),
                          ],
                        ),
                        if (_erroGeral != null) ...[
                          const SizedBox(height: SsSpacing.sm),
                          Text(_erroGeral!, style: t.bodyMedium?.copyWith(color: c.danger, height: 1.4)),
                        ],
                        const SizedBox(height: SsSpacing.lg),
                        SsButton.primary(label: 'Entrar', loading: _entrando, onPressed: _pronto ? _entrar : null),
                        const SizedBox(height: SsSpacing.lg),
                        _Rodape(destacar: _erroDeRede, onAlterar: _alterarServidor),
                        const SizedBox(height: SsSpacing.md),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Container(
      padding: const EdgeInsets.all(SsSpacing.sm),
      decoration: BoxDecoration(color: c.warningTint, borderRadius: BorderRadius.circular(SsRadii.md)),
      child: Row(
        children: [
          SsIcon(SsIcons.alerta, size: 20, color: c.warning),
          const SizedBox(width: SsSpacing.xs),
          Expanded(child: Text(texto, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: c.warning))),
        ],
      ),
    );
  }
}

/// Caixa de seleção dourada (24 px, raio 7) + "Lembrar acesso".
class _Lembrar extends StatelessWidget {
  const _Lembrar({required this.valor, required this.onChanged});
  final bool valor;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Semantics(
      checked: valor,
      button: true,
      child: InkWell(
        onTap: () => onChanged(!valor),
        borderRadius: BorderRadius.circular(SsRadii.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: SsMotion.fast,
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: valor ? c.accent : null,
                  borderRadius: BorderRadius.circular(7),
                  border: valor ? null : Border.all(color: c.borderStrong, width: 1.5),
                ),
                child: valor ? SsIcon(SsIcons.check, size: 16, color: c.onAccent, strokeWidth: 2) : null,
              ),
              const SizedBox(width: SsSpacing.sm),
              Text('Lembrar acesso', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rodape extends ConsumerWidget {
  const _Rodape({required this.onAlterar, this.destacar = false});
  final VoidCallback onAlterar;
  final bool destacar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final online = ref.watch(servidorOnlineProvider);
    final cor = switch (online) {
      AsyncData(value: true) => c.success,
      AsyncData(value: false) => c.danger,
      _ => c.textMuted,
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: cor, shape: BoxShape.circle)),
        const SizedBox(width: SsSpacing.xs),
        Flexible(
          child: Text(hostDe(ref.watch(apiUrlProvider)),
              style: t.bodySmall?.copyWith(color: c.textMuted), overflow: TextOverflow.ellipsis),
        ),
        Text('  ·  ', style: t.bodySmall?.copyWith(color: c.textMuted)),
        GestureDetector(
          onTap: onAlterar,
          child: Text(
            'alterar servidor',
            style: t.bodySmall?.copyWith(
              color: c.accent,
              fontWeight: FontWeight.w700,
              decoration: destacar ? TextDecoration.underline : null,
              decorationColor: c.accent,
            ),
          ),
        ),
      ],
    );
  }
}

/// Arcos concêntricos decorativos no canto (fundo do login).
class _Arcos extends StatelessWidget {
  const _Arcos({required this.cor});
  final Color cor;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(size: const Size(520, 520), painter: _ArcosPainter(cor)),
      );
}

class _ArcosPainter extends CustomPainter {
  _ArcosPainter(this.cor);
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = cor.withValues(alpha: 0.7);
    final centro = size.center(Offset.zero);
    canvas.drawCircle(centro, size.width * 0.36, p);
    canvas.drawCircle(centro, size.width * 0.5, p);
  }

  @override
  bool shouldRepaint(_ArcosPainter old) => old.cor != cor;
}
