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
import '../../caixa/data/caixa.dart';
import '../../caixa/ui/abrir_caixa_page.dart';
import '../../caixa/ui/caixa_widgets.dart' show EsqueletoCaixa;
import '../data/venda.dart';
import '../data/venda_resumo.dart';
import '../pdv/rascunho.dart';
import '../pdv/rascunho_controller.dart';
import 'pdv_sheets.dart';

/// Nova venda (`PDV-Carrinho`). Exige Vendas = Tudo, usuário com funcionário e caixa aberto
/// (senão abre o caixa na própria tela: `PDV-CaixaFechado`).
class PdvPage extends ConsumerWidget {
  const PdvPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioProvider);
    if (u == null) return const Scaffold(body: SizedBox.shrink());
    if (!u.pode(Modulo.vendas, Nivel.tudo)) {
      return const _Bloqueio(
        icon: SsIcons.cadeado,
        title: 'Sem permissão para vender',
        message: 'Seu perfil só pode ver as vendas. Peça ao dono da loja para liberar Vendas no seu perfil.',
      );
    }
    if (u.employeeId == null) {
      return const _Bloqueio(
        icon: SsIcons.pessoa,
        title: 'Usuário sem funcionário',
        message: 'Toda venda fica no nome de um funcionário. Peça ao dono da loja para vincular seu usuário a um funcionário em Acesso.',
      );
    }
    return switch (ref.watch(caixaAbertoProvider)) {
      AsyncData(value: null) => const AbrirCaixaPage(paraVender: true),
      AsyncData() => _Carrinho(funcionarioId: u.employeeId!, funcionarioNome: u.nome),
      AsyncError(:final error) => Scaffold(
          appBar: const SsTopBar(title: 'Nova venda', fechar: true),
          body: SsErrorState(error: error is ApiError ? error : null, onRetry: () => ref.invalidate(caixaAbertoProvider)),
        ),
      _ => const Scaffold(body: SafeArea(child: EsqueletoCaixa())),
    };
  }
}

class _Bloqueio extends StatelessWidget {
  const _Bloqueio({required this.icon, required this.title, required this.message});
  final SsIconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const SsTopBar(title: 'Nova venda', fechar: true),
        body: Center(child: SsEmptyState(icon: icon, title: title, message: message)),
      );
}

/// Fecha o PDV: a venda fica guardada no aparelho.
void sairDoPdv(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/vendas');
  }
}

class _Carrinho extends ConsumerStatefulWidget {
  const _Carrinho({required this.funcionarioId, required this.funcionarioNome});
  final String funcionarioId;
  final String funcionarioNome;

  @override
  ConsumerState<_Carrinho> createState() => _CarrinhoState();
}

class _CarrinhoState extends ConsumerState<_Carrinho> {
  @override
  void initState() {
    super.initState();
    // Começa (ou continua) a venda; fora do build porque muda o estado do provider.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(rascunhoProvider.notifier).iniciar(funcionarioId: widget.funcionarioId, funcionarioNome: widget.funcionarioNome);
    });
  }

  RascunhoController get _ctrl => ref.read(rascunhoProvider.notifier);

  Future<void> _desconto(ItemRascunho i) => showDescontoSheet(
        context,
        title: 'Desconto em ${i.nome}',
        subtitle: '${i.quantidade} × ${Fmt.moeda(i.preco)} = ${Fmt.moeda(i.bruto)}',
        desconto: i.desconto,
        acrescimo: i.acrescimo,
        aplicar: (d, a) {
          try {
            _ctrl.descontoItem(i.id, desconto: d, acrescimo: a);
            return null;
          } on ArgumentError catch (e) {
            return e.message as String;
          }
        },
      );

  Future<void> _descontoGeral(RascunhoVenda r) => showDescontoSheet(
        context,
        title: 'Desconto / acréscimo geral',
        subtitle: 'Vale para a venda toda, além do desconto de cada item.',
        desconto: r.desconto,
        acrescimo: r.acrescimo,
        aplicar: (d, a) {
          try {
            _ctrl.descontoGeral(desconto: d, acrescimo: a);
            return null;
          } on ArgumentError catch (e) {
            return e.message as String;
          }
        },
      );

  Future<void> _cliente(RascunhoVenda r) async {
    final res = await showClienteSheet(context, temCliente: r.cliente != null);
    if (res == null || !mounted) return;
    try {
      _ctrl.definirCliente(res.cliente);
    } on StateError catch (e) {
      showSsToast(context, e.message, tone: SsToastTone.error);
    }
  }

  void _remover(ItemRascunho i) {
    final (item, pos) = _ctrl.remover(i.id);
    showSsToast(
      context,
      '${item.nome} removido',
      tone: SsToastTone.info,
      actionLabel: 'Desfazer',
      onAction: () => _ctrl.restaurar(item, pos),
    );
  }

  Future<void> _mais(RascunhoVenda r) async {
    final acao = await showSsOptions<String>(context, title: 'Venda', options: const [
      SsOption('descartar', 'Descartar venda', subtitle: 'Tira os itens e os pagamentos deste aparelho'),
    ]);
    if (acao?.value != 'descartar' || !mounted) return;
    final ok = await showSsConfirm(
      context,
      title: 'Descartar esta venda?',
      consequences: [
        '${r.quantidadeItens == 1 ? 'O item sai' : 'Os ${r.quantidadeItens} itens saem'} do carrinho.',
        if (r.pagamentos.isNotEmpty) 'Os pagamentos lançados são apagados.',
        'O estoque não muda.',
      ],
      confirmLabel: 'Descartar',
      cancelLabel: 'Manter venda',
    );
    if (!ok || !mounted) return;
    // Se a venda já foi ao servidor (finalizar que caiu no meio), cancela lá também.
    try {
      final api = ref.read(vendasApiProvider);
      final s = await api.buscar(r.id);
      if (s != null && s.status == StatusVenda.aberta) await api.cancelar(r.id);
    } on ApiError catch (e) {
      if (mounted) showSsToast(context, e.isNetwork ? 'Sem conexão. Tente descartar de novo.' : e.message, tone: SsToastTone.error);
      return;
    }
    if (!mounted) return;
    _ctrl.descartar();
    showSsToast(context, 'Venda descartada');
    context.go('/vendas');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final r = ref.watch(rascunhoProvider);
    final leitor = ref.watch(leitorCodigoProvider);
    final caixaAberto = ref.watch(caixaAbertoProvider).value != null;
    final referencia = r?.referencia;

    return Scaffold(
      appBar: SsTopBar(
        title: 'Nova venda',
        subtitle: [
          if (referencia != null) '#$referencia',
          (r?.funcionarioNome ?? widget.funcionarioNome).split(' ').first,
          if (caixaAberto) 'caixa aberto',
        ].join(' · '),
        fechar: true,
        onBack: () => sairDoPdv(context),
        actions: [
          if (r != null && !r.vazio)
            SsIconButton(icon: SsIcons.maisHorizontal, label: 'Mais opções', size: 44, onPressed: () => _mais(r)),
          const SizedBox(width: SsSpacing.xs),
        ],
      ),
      body: r == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.xs, SsSpacing.md, SsSpacing.xl),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _Atalho(hint: 'Produto por nome ou código', onTap: () => context.push('/vendas/nova/adicionar')),
                    ),
                    if (leitor) ...[
                      const SizedBox(width: SsSpacing.xs),
                      SsIconButton(
                        icon: SsIcons.codigoBarras,
                        label: 'Ler código de barras',
                        fill: c.accent,
                        color: c.onAccent,
                        onPressed: () => context.push('/vendas/nova/adicionar?camera=1'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: SsSpacing.sm),
                Wrap(
                  spacing: SsSpacing.xs,
                  runSpacing: SsSpacing.xs,
                  children: [
                    _ChipCliente(
                      nome: r.cliente?.nome,
                      onTap: () => _cliente(r),
                      onLimpar: () => _ctrl.definirCliente(null),
                    ),
                    SsFilterChip(
                      label: (r.desconto > 0 || r.acrescimo > 0)
                          ? [
                              if (r.desconto > 0) 'desc. −${Fmt.moeda(r.desconto)}',
                              if (r.acrescimo > 0) 'acrés. +${Fmt.moeda(r.acrescimo)}',
                            ].join(' · ')
                          : '± Desconto / acréscimo geral',
                      selected: r.desconto > 0 || r.acrescimo > 0,
                      style: (r.desconto > 0 || r.acrescimo > 0) ? SsChipStyle.tint : SsChipStyle.add,
                      onTap: r.vazio ? null : () => _descontoGeral(r),
                    ),
                  ],
                ),
                const SizedBox(height: SsSpacing.sm),
                if (r.vazio)
                  const Padding(
                    padding: EdgeInsets.only(top: SsSpacing.xl),
                    child: SsEmptyState(
                      icon: SsIcons.vender,
                      title: 'Carrinho vazio',
                      message: 'Busque o produto pelo nome ou código para começar a venda.',
                    ),
                  )
                else ...[
                  for (final i in r.itens)
                    Padding(
                      padding: const EdgeInsets.only(bottom: SsSpacing.xs),
                      child: Dismissible(
                        key: ValueKey(i.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: SsSpacing.lg),
                          decoration: BoxDecoration(color: c.dangerBase, borderRadius: BorderRadius.circular(SsRadii.lg)),
                          child: Text('Remover', style: t.titleSmall?.copyWith(color: c.textPrimary)),
                        ),
                        onDismissed: (_) => _remover(i),
                        child: _ItemCard(
                          item: i,
                          onMais: () => _ctrl.alterarQuantidade(i.id, 1),
                          onMenos: () => _ctrl.alterarQuantidade(i.id, -1),
                          onDesconto: () => _desconto(i),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: SsSpacing.xs),
                    child: Text('Deslize o item para a esquerda para remover',
                        textAlign: TextAlign.center, style: t.bodySmall?.copyWith(color: c.textMuted)),
                  ),
                ],
              ],
            ),
      bottomNavigationBar: r == null ? null : _Rodape(r: r, onPagamento: () => context.push('/vendas/nova/pagamento')),
    );
  }
}

/// Campo de busca que só abre a tela de adicionar.
class _Atalho extends StatelessWidget {
  const _Atalho({required this.hint, required this.onTap});
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SsRadii.md), side: BorderSide(color: c.border)),
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SsRadii.md)),
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              const SizedBox(width: SsSpacing.md),
              SsIcon(SsIcons.buscar, size: 20, color: c.textMuted),
              const SizedBox(width: SsSpacing.sm),
              Expanded(
                child: Text(hint,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: c.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChipCliente extends StatelessWidget {
  const _ChipCliente({required this.nome, required this.onTap, required this.onLimpar});
  final String? nome;
  final VoidCallback onTap;
  final VoidCallback onLimpar;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final tem = nome != null;
    final fg = tem ? c.accent : c.textSecondary;
    return Material(
      color: tem ? c.accentTint : Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: tem ? c.accent : c.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: EdgeInsets.only(left: 12, right: tem ? 4 : 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SsIcon(SsIcons.pessoa, size: 16, color: fg),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(nome ?? 'Cliente',
                    style: t.labelLarge?.copyWith(color: tem ? c.textPrimary : fg, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              if (tem)
                Semantics(
                  button: true,
                  label: 'Tirar cliente',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onLimpar,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: SsIcon(SsIcons.fechar, size: 14, color: c.textMuted, strokeWidth: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item, required this.onMais, required this.onMenos, required this.onDesconto});
  final ItemRascunho item;
  final VoidCallback onMais;
  final VoidCallback onMenos;
  final VoidCallback onDesconto;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final i = item;
    final destaque = t.bodySmall?.copyWith(color: c.accent, fontWeight: FontWeight.w600);
    return SsCard(
      radius: SsRadii.xl,
      padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.md, SsSpacing.md, SsSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(i.nome, style: t.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: SsSpacing.sm),
              Text(Fmt.moeda(i.total), style: t.titleSmall),
            ],
          ),
          const SizedBox(height: 2),
          Wrap(
            children: [
              Text('${Fmt.moeda(i.preco)} un.', style: t.bodySmall?.copyWith(color: c.textMuted)),
              if (i.desconto > 0) ...[
                Text(' · ', style: t.bodySmall?.copyWith(color: c.textMuted)),
                Text('desc. −${Fmt.moeda(i.desconto)}', style: destaque),
              ],
              if (i.acrescimo > 0) ...[
                Text(' · ', style: t.bodySmall?.copyWith(color: c.textMuted)),
                Text('acrés. +${Fmt.moeda(i.acrescimo)}', style: destaque),
              ],
            ],
          ),
          const SizedBox(height: SsSpacing.sm),
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: c.surfaceSunken,
                  borderRadius: BorderRadius.circular(SsRadii.md),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SsIconButton(
                      icon: SsIcons.menos,
                      label: 'Menos uma ${i.nome}',
                      size: 40,
                      plain: true,
                      onPressed: i.quantidade > 1 ? onMenos : null,
                    ),
                    SizedBox(
                      width: 32,
                      child: Text('${i.quantidade}', textAlign: TextAlign.center, style: t.titleSmall),
                    ),
                    SsIconButton(
                      icon: SsIcons.mais,
                      label: 'Mais uma ${i.nome}',
                      size: 40,
                      plain: true,
                      onPressed: i.noMaximo ? null : onMais,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: SsSpacing.sm),
              Expanded(
                child: i.noMaximo
                    ? Text('Máx. em estoque (${i.estoque})', style: t.bodySmall?.copyWith(color: c.warning, fontWeight: FontWeight.w600))
                    : const SizedBox.shrink(),
              ),
              SsIconButton(
                icon: SsIcons.percentual,
                label: 'Desconto em ${i.nome}',
                size: 40,
                color: c.accent,
                onPressed: onDesconto,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Rodape extends StatelessWidget {
  const _Rodape({required this.r, required this.onPagamento});
  final RascunhoVenda r;
  final VoidCallback onPagamento;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final n = r.quantidadeItens;
    final ajuste = r.acrescimos - r.descontos;
    return SsActionBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${n == 1 ? '1 item' : '$n itens'} · subtotal ${Fmt.moeda(r.subtotal)}',
                    style: t.bodySmall?.copyWith(color: c.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (ajuste.abs() >= 0.005)
                Text(
                  ajuste < 0 ? 'descontos −${Fmt.moeda(-ajuste)}' : 'acréscimos +${Fmt.moeda(ajuste)}',
                  style: t.bodySmall?.copyWith(color: c.accent),
                ),
            ],
          ),
          const SizedBox(height: SsSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Total', style: t.bodySmall?.copyWith(color: c.textMuted)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(Fmt.moeda(r.total), style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: SsSpacing.sm),
              SsButton.primary(
                label: 'Pagamento',
                expand: false,
                onPressed: r.vazio ? null : onPagamento,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
