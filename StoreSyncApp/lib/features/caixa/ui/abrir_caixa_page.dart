import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_error.dart';
import '../../../core/auth/session.dart';
import '../../../core/auth/usuario.dart';
import '../../../core/format/formatters.dart';
import '../../../core/providers.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../../acesso/sem_permissao.dart';
import '../data/caixa.dart';
import 'caixa_widgets.dart';

/// Último caixa fechado: o que ficou na gaveta vira a sugestão do valor inicial.
final ultimoFechadoProvider = FutureProvider.autoDispose<Caixa?>((ref) async {
  try {
    return await ref.watch(caixaApiProvider).ultimoFechado();
  } on ApiError {
    return null; // Sem sugestão; dá para abrir do mesmo jeito.
  }
});

/// Abrir caixa (`Caixa-Abrir`). Com [paraVender], é a tela do PDV com o caixa fechado
/// (`PDV-CaixaFechado`): abre e continua na venda.
class AbrirCaixaPage extends ConsumerWidget {
  const AbrirCaixaPage({super.key, this.paraVender = false});
  final bool paraVender;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ultimo = ref.watch(ultimoFechadoProvider);
    return switch (ultimo) {
      AsyncData(:final value) => _AbrirForm(ultimo: value, paraVender: paraVender),
      AsyncError() => _AbrirForm(ultimo: null, paraVender: paraVender),
      _ => const Scaffold(body: SafeArea(child: EsqueletoCaixa())),
    };
  }
}

class _AbrirForm extends ConsumerStatefulWidget {
  const _AbrirForm({required this.ultimo, required this.paraVender});
  final Caixa? ultimo;
  final bool paraVender;

  @override
  ConsumerState<_AbrirForm> createState() => _AbrirFormState();
}

class _AbrirFormState extends ConsumerState<_AbrirForm> {
  late double? _valor = widget.ultimo?.valorFechamento;
  bool _enviando = false;

  Future<void> _abrir() async {
    if (!(ref.read(usuarioProvider)?.pode(Modulo.caixa, Nivel.tudo) ?? false)) {
      await avisarSemPermissao(context, acao: 'Abrir o caixa', modulo: Modulo.caixa);
      return;
    }
    setState(() => _enviando = true);
    try {
      await ref.read(caixaApiProvider).abrir(_valor!);
      if (!mounted) return;
      caixaMudou(ref);
      showSsToast(context, 'Caixa aberto');
      // No PDV a própria tela troca para o carrinho quando o caixa abre.
      if (!widget.paraVender) context.pushReplacement('/caixa/atual');
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _enviando = false);
      showSsToast(context, e.message, tone: SsToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final agora = ref.watch(relogioProvider)();
    final u = widget.ultimo;
    final sugestao = u?.valorFechamento;
    final quando = u?.fechamento ?? u?.abertura;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(SsSpacing.lg, SsSpacing.xs, SsSpacing.lg, SsSpacing.xl),
          children: [
            Row(
              children: [
                Transform.translate(
                  offset: const Offset(-10, 0),
                  child: SsIconButton(
                    icon: SsIcons.fechar,
                    label: 'Fechar',
                    size: 44,
                    plain: true,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
                const Spacer(),
                const StatusCaixaPill(aberto: false, rotulo: 'Caixa fechado'),
              ],
            ),
            const SizedBox(height: SsSpacing.xxl),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.accentTint, borderRadius: BorderRadius.circular(SsRadii.xl)),
                child: SsIcon(SsIcons.caixaFechado, size: 30, color: c.accent, strokeWidth: 1.4),
              ),
            ),
            const SizedBox(height: SsSpacing.lg),
            Text(widget.paraVender ? 'Abra o caixa para vender' : 'Abrir caixa',
                style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: SsSpacing.xs),
            Text(
              widget.paraVender
                  ? 'Toda venda entra num caixa aberto. Conte o dinheiro da gaveta agora e informe abaixo: ele vira o valor inicial.'
                  : 'Conte o dinheiro da gaveta e informe o valor inicial. Ele é a base do valor esperado no fechamento.',
              style: t.bodyLarge?.copyWith(color: c.textSecondary, height: 1.45),
            ),
            const SizedBox(height: SsSpacing.xl),
            SsMoneyField(
              label: 'Valor inicial em dinheiro',
              autofocus: true,
              value: _valor,
              helperText: sugestao == null || quando == null
                  ? null
                  : 'Ficou na gaveta no fechamento de ${diaRelativo(quando, agora: agora)}: ${Fmt.moeda(sugestao)}',
              onChanged: (v) => setState(() => _valor = v),
              onSubmitted: _valor == null ? null : _abrir,
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(SsSpacing.lg, SsSpacing.sm, SsSpacing.lg, SsSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SsButton.primary(
                label: widget.paraVender ? 'Abrir caixa e vender' : 'Abrir caixa',
                loading: _enviando,
                onPressed: _valor == null ? null : _abrir,
              ),
              const SizedBox(height: SsSpacing.xs),
              SsButton.ghost(label: widget.paraVender ? 'Agora não' : 'Cancelar', onPressed: _enviando ? null : () => Navigator.of(context).maybePop()),
            ],
          ),
        ),
      ),
    );
  }
}
