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
import 'movimento_sheet.dart';

/// Caixa aberto (`Caixa-Atual`): dinheiro esperado, composição, formas e movimentações.
class CaixaAtualPage extends ConsumerWidget {
  const CaixaAtualPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final atual = ref.watch(caixaAtualProvider);
    return switch (atual) {
      AsyncData(value: final Caixa cx) => CaixaAbertoView(caixa: cx),
      AsyncData() => const SemCaixaAberto(),
      AsyncError(:final error) when !atual.isLoading => Scaffold(
          appBar: const SsTopBar(title: 'Caixa'),
          body: SsErrorState(error: error is ApiError ? error : null, onRetry: () => caixaMudou(ref)),
        ),
      _ => const Scaffold(appBar: SsTopBar(title: 'Caixa'), body: EsqueletoCaixa()),
    };
  }
}

/// Nenhum caixa aberto: explica e oferece abrir.
class SemCaixaAberto extends ConsumerWidget {
  const SemCaixaAberto({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pode = ref.watch(usuarioProvider)?.pode(Modulo.caixa, Nivel.tudo) ?? false;
    return Scaffold(
      appBar: const SsTopBar(title: 'Caixa', actions: [StatusCaixaPill(aberto: false, rotulo: 'Caixa fechado'), SizedBox(width: SsSpacing.sm)]),
      body: SsEmptyState(
        icon: SsIcons.caixaFechado,
        title: 'Nenhum caixa aberto',
        message: 'Abra o caixa com o dinheiro da gaveta para começar a vender.',
        actionLabel: 'Abrir caixa',
        onAction: () => pode
            ? context.pushReplacement('/caixa/abrir')
            : avisarSemPermissao(context, acao: 'Abrir o caixa', modulo: Modulo.caixa),
      ),
    );
  }
}

class CaixaAbertoView extends ConsumerWidget {
  const CaixaAbertoView({super.key, required this.caixa});
  final Caixa caixa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final agora = ref.watch(relogioProvider)();
    final pode = ref.watch(usuarioProvider)?.pode(Modulo.caixa, Nivel.tudo) ?? false;

    Future<void> movimentar() async {
      if (!pode) {
        await avisarSemPermissao(context, acao: 'Registrar sangria ou suprimento', modulo: Modulo.caixa);
        return;
      }
      final tipo = await abrirMovimentacao(context, caixa);
      if (tipo == null || !context.mounted) return;
      caixaMudou(ref);
      showSsToast(context, '${tipo.rotulo} registrada');
    }

    void fechar() {
      if (!pode) {
        avisarSemPermissao(context, acao: 'Fechar o caixa', modulo: Modulo.caixa);
        return;
      }
      context.push('/caixa/atual/fechar');
    }

    return Scaffold(
      appBar: SsTopBar(
        title: caixa.titulo(agora: agora),
        subtitle: 'Aberto ${diaRelativo(caixa.abertura, agora: agora)} às ${Fmt.hora(caixa.abertura)}',
        actions: const [StatusCaixaPill(aberto: true), SizedBox(width: SsSpacing.sm)],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          caixaMudou(ref);
          try {
            await ref.read(caixaAtualProvider.future);
          } on Object {
            // O erro aparece na própria tela.
          }
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.xs, SsSpacing.md, SsSpacing.xl),
          children: [
            CartaoCaixa(children: [
              Text('Dinheiro esperado na gaveta', style: t.bodyMedium?.copyWith(color: c.textSecondary, fontSize: 14.5)),
              const SizedBox(height: SsSpacing.xxs),
              Text(Fmt.moeda(caixa.saldoEsperado ?? 0), style: SsTypography.moneyDisplay(c.textPrimary).copyWith(fontSize: 32)),
              const DivisorCartao(),
              ComposicaoGaveta(caixa: caixa),
            ]),
            VendasPorForma(caixa: caixa),
            MovimentacoesCaixa(caixa: caixa),
          ],
        ),
      ),
      bottomNavigationBar: SsActionBar(
        child: Row(
          children: [
            Expanded(
              child: SsButton.secondary(
                label: 'Sangria / suprimento',
                icon: pode ? null : SsIcons.cadeado,
                onPressed: movimentar,
              ),
            ),
            const SizedBox(width: SsSpacing.sm),
            Expanded(
              child: SsButton.primary(
                label: 'Fechar caixa',
                icon: pode ? null : SsIcons.cadeado,
                onPressed: fechar,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
