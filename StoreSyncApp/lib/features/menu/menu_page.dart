import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/session.dart';
import '../../core/auth/usuario.dart';
import '../../core/format/formatters.dart';
import '../../theme/ss_theme.dart';
import '../../ui/ui.dart';
import '../acesso/sem_permissao.dart';
import '../caixa/data/caixa.dart';

/// Menu (`Shell-Menu`): usuário + caixa, Cadastros em grade, Gestão em lista.
class MenuPage extends ConsumerWidget {
  const MenuPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioProvider);
    if (u == null) return const Scaffold();
    final c = context.ss;
    final caixa = ref.watch(caixaAbertoProvider).value;

    final cadastros = <(SsIconData, String, String)>[
      if (u.pode(Modulo.cadastros)) ...[
        (SsIcons.produto, 'Produtos', '/produtos'),
        (SsIcons.categoria, 'Categorias', '/categorias'),
        (SsIcons.clientes, 'Clientes', '/clientes'),
        (SsIcons.funcionarios, 'Funcionários', '/funcionarios'),
        (SsIcons.formasPagamento, 'Formas de pagto.', '/formas-pagamento'),
      ],
      if (u.pode(Modulo.dashboards)) (SsIcons.dashboards, 'Dashboards', '/dashboards'),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(caixaAbertoProvider);
            await ref.read(sessaoProvider.notifier).atualizar();
          },
          child: ListView(
            padding: EdgeInsets.fromLTRB(SsSpacing.lg, SsSpacing.md, SsSpacing.lg, MediaQuery.paddingOf(context).bottom + SsSpacing.xl),
            children: [
              Row(
                children: [
                  Expanded(child: Text('Menu', style: Theme.of(context).textTheme.headlineMedium)),
                  SsIconButton(icon: SsIcons.buscar, label: 'Buscar', onPressed: () => context.push('/busca')),
                ],
              ),
              const SizedBox(height: SsSpacing.md),
              _CartaoUsuario(usuario: u, caixa: caixa),
              if (cadastros.isNotEmpty) ...[
                const SsSectionLabel('Cadastros'),
                _Grade(itens: cadastros),
              ],
              const SsSectionLabel('Gestão'),
              SsCard(
                padding: EdgeInsets.zero,
                radius: SsRadii.xl,
                child: Column(
                  children: [
                    if (u.pode(Modulo.caixa))
                      SsNavRow(
                        icon: SsIcons.caixaMenu,
                        label: 'Caixa',
                        info: caixa == null ? 'Fechado' : 'Aberto',
                        infoColor: caixa == null ? c.textMuted : c.success,
                        onTap: () => context.push('/caixa'),
                      ),
                    if (u.pode(Modulo.comissoes))
                      SsNavRow(icon: SsIcons.comissoes, label: 'Comissões', onTap: () => context.push('/comissoes')),
                    if (u.pode(Modulo.usuarios))
                      SsNavRow(
                        icon: SsIcons.usuariosPerfis,
                        label: 'Usuários e perfis',
                        info: u.isAdmin ? 'ADMIN' : null,
                        onTap: () => context.push('/usuarios'),
                      ),
                    SsNavRow(
                      icon: SsIcons.configuracoes,
                      label: 'Configurações',
                      divider: false,
                      onTap: () => context.push('/config'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CartaoUsuario extends ConsumerWidget {
  const _CartaoUsuario({required this.usuario, required this.caixa});
  final Usuario usuario;
  final Caixa? caixa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final veCaixa = usuario.pode(Modulo.vendas);
    final podeCaixa = usuario.pode(Modulo.caixa, Nivel.tudo);
    final cx = caixa;

    void acaoCaixa() {
      if (!podeCaixa) {
        avisarSemPermissao(context, acao: cx == null ? 'Abrir o caixa' : 'Fechar o caixa', modulo: Modulo.caixa);
        return;
      }
      context.push(cx == null ? '/caixa/abrir' : '/caixa/atual/fechar');
    }

    return SsCard(
      padding: EdgeInsets.zero,
      radius: SsRadii.xl,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.md, SsSpacing.xs, SsSpacing.md),
            child: Row(
              children: [
                SsAvatar.initials(usuario.nome, size: 44),
                const SizedBox(width: SsSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(usuario.nome, style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(usuario.perfil, style: t.bodyMedium?.copyWith(color: c.textMuted)),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => ref.read(sessaoProvider.notifier).sair(),
                  style: TextButton.styleFrom(foregroundColor: c.danger),
                  icon: SsIcon(SsIcons.sair, size: 20, color: c.danger),
                  label: const Text('Sair'),
                ),
              ],
            ),
          ),
          if (veCaixa) ...[
            Divider(height: 1, color: c.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.sm, SsSpacing.sm, SsSpacing.sm),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: cx == null ? c.textMuted : c.success, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: SsSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cx == null ? 'Caixa fechado' : 'Caixa aberto · ${Fmt.hora(cx.abertura)}',
                            style: t.titleSmall),
                        if (cx?.saldoEsperado != null)
                          Text('${Fmt.moeda(cx!.saldoEsperado!)} em dinheiro', style: t.bodySmall?.copyWith(color: c.textMuted)),
                      ],
                    ),
                  ),
                  SsButton.secondary(
                    label: cx == null ? 'Abrir caixa' : 'Fechar caixa',
                    icon: podeCaixa ? null : SsIcons.cadeado,
                    expand: false,
                    height: 44,
                    onPressed: acaoCaixa,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Grade de 3 colunas com os cadastros.
class _Grade extends StatelessWidget {
  const _Grade({required this.itens});
  final List<(SsIconData, String, String)> itens;

  @override
  Widget build(BuildContext context) {
    final linhas = <List<(SsIconData, String, String)>>[
      for (var i = 0; i < itens.length; i += 3) itens.sublist(i, (i + 3).clamp(0, itens.length)),
    ];
    return Column(
      children: [
        for (final (n, linha) in linhas.indexed) ...[
          if (n > 0) const SizedBox(height: SsSpacing.sm),
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: SsSpacing.sm),
                Expanded(child: i < linha.length ? _Tile(item: linha[i]) : const SizedBox.shrink()),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.item});
  final (SsIconData, String, String) item;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final (icone, rotulo, rota) = item;
    return SsCard(
      padding: const EdgeInsets.all(SsSpacing.sm + 2),
      onTap: () => context.push(rota),
      child: SizedBox(
        height: 60,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SsIcon(icone, size: 22, color: c.accent),
            Text(rotulo,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(height: 1.15), maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
