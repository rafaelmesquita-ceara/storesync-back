import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_error.dart';
import '../../../core/auth/session.dart';
import '../../../core/auth/usuario.dart';
import '../../../core/format/formatters.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../../caixa/data/caixa.dart';
import '../../vendas/ui/venda_tile.dart';
import '../data/inicio.dart';

/// Início (`A-Inicio` / `Inicio-Vendedor`): o conteúdo muda conforme o acesso.
class InicioPage extends ConsumerWidget {
  const InicioPage({super.key});

  Future<void> _recarregar(WidgetRef ref) async {
    ref.invalidate(caixaAbertoProvider);
    ref.invalidate(inicioProvider);
    try {
      await ref.read(inicioProvider.future);
    } on Object {
      // O erro aparece na própria tela.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(usuarioProvider);
    final inicio = ref.watch(inicioProvider);
    final fundo = MediaQuery.paddingOf(context).bottom;
    if (usuario == null) return const Scaffold();

    final vendedorView = usuario.vendedor;
    final cabecalho = Padding(
      padding: const EdgeInsets.fromLTRB(SsSpacing.lg, SsSpacing.md, SsSpacing.lg, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Saudacao(usuario: usuario),
          const SizedBox(height: SsSpacing.md),
          _BuscaAtalho(
            hint: vendedorView ? 'Buscar produto, preço ou cliente…' : 'Buscar telas, produtos, clientes…',
            onTap: () => context.push('/busca'),
          ),
          const SizedBox(height: SsSpacing.md),
        ],
      ),
    );

    final List<Widget> corpo = switch (inicio) {
      AsyncData(:final value) => value.loja != null && !vendedorView
          ? _loja(context, ref, value.loja!, usuario)
          : value.vendedor != null
              ? _vendedor(context, value.vendedor!)
              : [const _SemDados()],
      AsyncError(:final error) when !inicio.isLoading => [
          SizedBox(
            height: 360,
            child: SsErrorState(error: error is ApiError ? error : null, onRetry: () => ref.invalidate(inicioProvider)),
          ),
        ],
      _ => [const _Esqueleto()],
    };

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => _recarregar(ref),
          child: ListView(
            padding: EdgeInsets.only(bottom: fundo + SsSpacing.xl),
            children: [cabecalho, ...corpo],
          ),
        ),
      ),
    );
  }

  List<Widget> _loja(BuildContext context, WidgetRef ref, InicioLoja l, Usuario u) {
    final c = context.ss;
    return [
      _Pad(
        child: _CartaoVendas(
          titulo: 'Vendas hoje',
          topoDireita: l.delta == null ? null : _DeltaPill(texto: '${SsDelta.texto(l.delta)} vs. ontem', bom: l.delta! >= 0),
          valor: l.vendasHoje,
          meta: l.meta,
          rotuloMeta: 'Meta do dia',
          semMeta: u.isAdmin
              ? TextButton(
                  onPressed: () => context.push('/config'),
                  style: TextButton.styleFrom(foregroundColor: c.accent, padding: EdgeInsets.zero, minimumSize: const Size(0, 36)),
                  child: const Text('Definir meta do dia'),
                )
              : null,
          rodape: Row(
            children: [
              Expanded(flex: 3, child: _Numero(rotulo: 'Vendas', valor: Fmt.inteiro(l.vendas))),
              Expanded(flex: 4, child: _Numero(rotulo: 'Ticket médio', valor: Fmt.moeda(l.ticketMedio))),
              Expanded(flex: 2, child: _Numero(rotulo: 'Itens', valor: Fmt.inteiro(l.itens))),
            ],
          ),
        ),
      ),
      const SizedBox(height: SsSpacing.md),
      _Pad(
        child: _DoisCartoes(
          esquerda: _CartaoMini(
            rotulo: 'A receber hoje',
            valor: Fmt.moeda(l.aReceberHoje),
            legenda: _titulos(l.aReceberHojeQtd),
            onTap: () => context.go('/financeiro?tipo=receber'),
          ),
          direita: _CartaoMini(
            rotulo: 'A pagar vencido',
            valor: Fmt.moeda(l.aPagarVencido),
            legenda: l.aPagarVencidoQtd == 0
                ? 'Nada vencido'
                : [_titulos(l.aPagarVencidoQtd), if (l.aPagarVencidoDias != null) _dias(l.aPagarVencidoDias!)].join(' · '),
            alerta: l.aPagarVencidoQtd > 0,
            onTap: () => context.go('/financeiro?tipo=pagar'),
          ),
        ),
      ),
      const SizedBox(height: SsSpacing.xl),
      _Pad(
        child: _TituloSecao(
          'Últimas vendas',
          acao: u.pode(Modulo.vendas) ? ('Ver todas', () => context.go('/vendas')) : null,
        ),
      ),
      if (l.ultimasVendas.isEmpty)
        const _Pad(child: _Vazio('Nenhuma venda hoje ainda.'))
      else
        for (final (i, v) in l.ultimasVendas.indexed)
          _ListaPad(
            child: VendaTile(
              venda: v,
              divider: i < l.ultimasVendas.length - 1,
              onTap: () => context.push('/vendas/${v.id}'),
            ),
          ),
    ];
  }

  List<Widget> _vendedor(BuildContext context, InicioVendedor v) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final aberta = v.vendasAbertas.firstOrNull;
    return [
      _Pad(
        child: _CartaoVendas(
          titulo: 'Minhas vendas hoje',
          topoDireita: Text(v.vendasHoje == 1 ? '1 venda' : '${v.vendasHoje} vendas', style: t.bodyMedium?.copyWith(color: c.textMuted)),
          valor: v.totalHoje,
          meta: v.meta,
          rotuloMeta: 'Minha meta do dia',
        ),
      ),
      const SizedBox(height: SsSpacing.md),
      _Pad(
        child: _DoisCartoes(
          esquerda: _CartaoMini(
            rotulo: 'Comissão do mês',
            valor: Fmt.moeda(v.comissaoPrevia),
            valorCor: c.accent,
            legenda: 'prévia · ${Fmt.percentual(v.comissaoTaxa)}',
          ),
          direita: _CartaoMini(
            rotulo: 'Vendas abertas',
            valor: Fmt.inteiro(v.vendasAbertas.length),
            rodape: aberta == null
                ? Text('Nenhuma aberta', style: t.bodyMedium?.copyWith(color: c.textMuted))
                : GestureDetector(
                    onTap: () => context.push('/vendas/${aberta.id}'),
                    child: Text('Retomar #${aberta.referencia} →',
                        style: t.bodyMedium?.copyWith(color: c.accent, fontWeight: FontWeight.w700)),
                  ),
          ),
        ),
      ),
      const SizedBox(height: SsSpacing.xl),
      const _Pad(child: _TituloSecao('Acabando no estoque')),
      if (v.acabando.isEmpty)
        const _Pad(child: _Vazio('Nenhum produto acabando.'))
      else
        for (final (i, p) in v.acabando.indexed)
          _ListaPad(
            child: SsListItem(
              title: p.titulo,
              trailing: Text(
                p.tag == 'zerado' ? 'Sem estoque' : (p.valorTexto ?? Fmt.quantidade(p.valor ?? 0)),
                style: t.labelLarge?.copyWith(color: p.tag == 'zerado' ? c.danger : c.warning),
              ),
              divider: i < v.acabando.length - 1,
              onTap: p.id == null ? null : () => context.push('/produtos/${p.id}'),
            ),
          ),
    ];
  }

  static String _titulos(int n) => switch (n) { 0 => 'Nenhum título', 1 => '1 título', _ => '$n títulos' };
  static String _dias(int n) => n == 1 ? '1 dia' : '$n dias';
}

class _Pad extends StatelessWidget {
  const _Pad({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: SsSpacing.lg), child: child);
}

/// Itens de lista já têm margem própria (16); completa até a margem da tela (20).
class _ListaPad extends StatelessWidget {
  const _ListaPad({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: SsSpacing.lg - SsSpacing.screen),
        child: child,
      );
}

class _Saudacao extends ConsumerWidget {
  const _Saudacao({required this.usuario});
  final Usuario usuario;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final hoje = DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(DateTime.now());
    final caixa = ref.watch(caixaAbertoProvider);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(hoje[0].toUpperCase() + hoje.substring(1), style: t.bodyMedium?.copyWith(color: c.textMuted)),
              const SizedBox(height: 2),
              Text('Olá, ${usuario.primeiroNome}', style: t.headlineSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        if (usuario.pode(Modulo.vendas))
          switch (caixa) {
            AsyncData(:final value) => SsCashStatus(
                aberto: value != null,
                onTap: usuario.pode(Modulo.caixa) ? () => context.push(value != null ? '/caixa/atual' : '/caixa/abrir') : null,
              ),
            _ => const SizedBox.shrink(),
          },
      ],
    );
  }
}

/// Parece um campo de busca; abre a busca global.
class _BuscaAtalho extends StatelessWidget {
  const _BuscaAtalho({required this.hint, required this.onTap});
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Semantics(
      button: true,
      label: 'Buscar',
      child: Material(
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
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: c.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeltaPill extends StatelessWidget {
  const _DeltaPill({required this.texto, required this.bom});
  final String texto;
  final bool bom;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bom ? c.successTint : c.dangerTint, borderRadius: BorderRadius.circular(SsRadii.pill)),
      child: Text(texto, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: bom ? c.success : c.danger)),
    );
  }
}

/// Cartão grande: título, valor em destaque, barra de meta e rodapé opcional.
class _CartaoVendas extends StatelessWidget {
  const _CartaoVendas({
    required this.titulo,
    required this.valor,
    required this.rotuloMeta,
    this.topoDireita,
    this.meta,
    this.semMeta,
    this.rodape,
  });

  final String titulo;
  final Widget? topoDireita;
  final double valor;
  final double? meta;
  final String rotuloMeta;
  final Widget? semMeta;
  final Widget? rodape;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final m = meta;
    final fracao = m == null || m <= 0 ? null : valor / m;
    return SsCard(
      radius: SsRadii.xl,
      padding: const EdgeInsets.all(SsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(titulo, style: t.bodyLarge?.copyWith(color: c.textSecondary))),
              ?topoDireita,
            ],
          ),
          const SizedBox(height: SsSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('R\$ ', style: t.titleLarge?.copyWith(color: c.textSecondary, fontWeight: FontWeight.w400)),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(Fmt.valor(valor),
                      style: t.displaySmall?.copyWith(fontWeight: FontWeight.w700, color: c.textPrimary, height: 1.1)),
                ),
              ),
            ],
          ),
          if (fracao != null) ...[
            const SizedBox(height: SsSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(SsRadii.pill),
              child: SizedBox(
                height: 6,
                child: Stack(
                  children: [
                    Positioned.fill(child: ColoredBox(color: c.surfaceRaised)),
                    FractionallySizedBox(
                      key: const Key('meta-barra'),
                      alignment: Alignment.centerLeft,
                      widthFactor: fracao.clamp(0.0, 1.0),
                      heightFactor: 1,
                      child: ColoredBox(color: c.accent),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: SsSpacing.xs),
            Row(
              children: [
                Expanded(child: Text('$rotuloMeta ${Fmt.moeda(m!)}', style: t.bodySmall?.copyWith(color: c.textMuted))),
                Text('${(fracao * 100).round()}%', style: t.labelLarge?.copyWith(color: c.accent, fontWeight: FontWeight.w700)),
              ],
            ),
          ] else if (semMeta != null) ...[
            const SizedBox(height: SsSpacing.xs),
            Align(alignment: Alignment.centerLeft, child: semMeta),
          ],
          if (rodape != null) ...[
            const SizedBox(height: SsSpacing.md),
            Divider(height: 1, color: c.border),
            const SizedBox(height: SsSpacing.md),
            rodape!,
          ],
        ],
      ),
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero({required this.rotulo, required this.valor});
  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rotulo, style: t.bodySmall?.copyWith(color: c.textMuted)),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(valor, style: t.titleMedium)),
      ],
    );
  }
}

class _DoisCartoes extends StatelessWidget {
  const _DoisCartoes({required this.esquerda, required this.direita});
  final Widget esquerda;
  final Widget direita;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Expanded(child: esquerda), const SizedBox(width: SsSpacing.sm), Expanded(child: direita)],
        ),
      );
}

class _CartaoMini extends StatelessWidget {
  const _CartaoMini({required this.rotulo, required this.valor, this.legenda, this.rodape, this.valorCor, this.alerta = false, this.onTap});
  final String rotulo;
  final String valor;
  final String? legenda;
  final Widget? rodape;
  final Color? valorCor;
  final bool alerta;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return SsCard(
      onTap: onTap,
      borderColor: alerta ? c.warning.withValues(alpha: 0.45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: t.bodyMedium?.copyWith(color: alerta ? c.warning : c.textMuted)),
          const SizedBox(height: SsSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(valor, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: valorCor)),
          ),
          const SizedBox(height: SsSpacing.xs),
          if (legenda != null) Text(legenda!, style: t.bodyMedium?.copyWith(color: c.textMuted)),
          ?rodape,
        ],
      ),
    );
  }
}

class _TituloSecao extends StatelessWidget {
  const _TituloSecao(this.texto, {this.acao});
  final String texto;
  final (String, VoidCallback)? acao;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: SsSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Text(texto, style: t.titleMedium)),
          if (acao != null)
            TextButton(
              onPressed: acao!.$2,
              style: TextButton.styleFrom(foregroundColor: c.accent, padding: EdgeInsets.zero, minimumSize: const Size(0, 36)),
              child: Text(acao!.$1),
            ),
        ],
      ),
    );
  }
}

class _Vazio extends StatelessWidget {
  const _Vazio(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: SsSpacing.lg),
        child: Text(texto, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.ss.textMuted)),
      );
}

class _SemDados extends StatelessWidget {
  const _SemDados();

  @override
  Widget build(BuildContext context) => const SizedBox(
        height: 320,
        child: SsEmptyState(icon: SsIcons.inicio, title: 'Nada para mostrar', message: 'Seu usuário não tem um funcionário vinculado.'),
      );
}

class _Esqueleto extends StatelessWidget {
  const _Esqueleto();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: SsSpacing.lg),
        child: SsShimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SsSkeletonBox(height: 220, radius: SsRadii.xl),
              SizedBox(height: SsSpacing.md),
              Row(children: [
                Expanded(child: SsSkeletonBox(height: 112, radius: SsRadii.lg)),
                SizedBox(width: SsSpacing.sm),
                Expanded(child: SsSkeletonBox(height: 112, radius: SsRadii.lg)),
              ]),
              SizedBox(height: SsSpacing.xl),
              SsSkeletonBox(width: 140, height: 16, strong: true),
            ],
          ),
        ),
      );
}
