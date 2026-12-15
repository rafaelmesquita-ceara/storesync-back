import 'package:flutter/material.dart';

import '../core/format/formatters.dart';
import '../theme/ss_theme.dart';
import '../ui/ui.dart';

/// Catálogo de componentes (só em debug, rota `/dev/componentes`), para conferir com
/// `Componentes.png` do design.
class CatalogoComponentes extends StatefulWidget {
  const CatalogoComponentes({super.key});

  @override
  State<CatalogoComponentes> createState() => _CatalogoComponentesState();
}

class _CatalogoComponentesState extends State<CatalogoComponentes> {
  String _tipo = 'receber';
  String _chip = 'Hoje';
  double? _valor = 1234.56;
  String? _forma = 'pix';
  DateTime? _data = DateTime(2026, 12, 14);
  bool _carregando = false;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    const gap = SizedBox(height: SsSpacing.sm);
    return Scaffold(
      appBar: const SsTopBar(title: 'Componentes', subtitle: 'Catálogo de desenvolvimento'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(SsSpacing.screen, 0, SsSpacing.screen, SsSpacing.x4),
        children: [
          const SsSectionLabel('Botões'),
          SsButton.primary(
            label: 'Finalizar venda',
            shortcut: 'F8',
            loading: _carregando,
            onPressed: () async {
              setState(() => _carregando = true);
              await Future<void>.delayed(const Duration(seconds: 2));
              if (mounted) setState(() => _carregando = false);
            },
          ),
          gap,
          SsButton.secondary(label: 'Adicionar cliente', icon: SsIcons.clienteNovo, onPressed: () {}),
          gap,
          Row(
            children: [
              Expanded(
                child: SsButton.ghost(label: 'Cancelar', onPressed: () {}),
              ),
              const SizedBox(width: SsSpacing.sm),
              Expanded(
                child: SsButton.destructive(label: 'Excluir', onPressed: () {}),
              ),
            ],
          ),
          gap,
          const SsButton.primary(label: 'Desabilitado', onPressed: null),
          gap,
          Row(
            children: [
              SsIconButton(icon: SsIcons.buscar, label: 'Buscar', onPressed: () {}),
              const SizedBox(width: SsSpacing.xs),
              SsIconButton(icon: SsIcons.maisVertical, label: 'Mais', onPressed: () {}),
              const SizedBox(width: SsSpacing.xs),
              const SsKbd('Ctrl K'),
            ],
          ),
          const SsSectionLabel('Campos'),
          const SsTextField(label: 'Nome', hint: 'Nome do produto'),
          gap,
          const SsTextField(label: 'Código de barras', errorText: 'Já existe um produto com este código.'),
          gap,
          SsMoneyField(label: 'Valor', value: _valor, onChanged: (v) => setState(() => _valor = v)),
          gap,
          const SsDocumentField(label: 'Documento'),
          gap,
          SsSelectField<String>(
            label: 'Forma de pagamento',
            value: _forma,
            options: const [
              SsOption('pix', 'Pix'),
              SsOption('dinheiro', 'Dinheiro'),
              SsOption('credito', 'Crédito', subtitle: 'Taxa 3,2%'),
            ],
            onChanged: (v) => setState(() => _forma = v),
          ),
          gap,
          SsDateField(label: 'Vencimento', value: _data, onChanged: (v) => setState(() => _data = v)),
          gap,
          SsSearchField(hint: 'Buscar produto ou código', onChanged: (_) {}, onScan: () {}),
          const SsSectionLabel('Chips e alternâncias'),
          SsSegmented<String>(
            options: const [SsOption('pagar', 'Pagar'), SsOption('receber', 'Receber')],
            value: _tipo,
            onChanged: (v) => setState(() => _tipo = v),
          ),
          gap,
          SsChipBar(
            padding: EdgeInsets.zero,
            children: [
              for (final l in ['Hoje', '7 dias', '30 dias'])
                SsFilterChip(label: l, selected: _chip == l, onTap: () => setState(() => _chip = l)),
              SsFilterChip(label: 'Situação', dropdown: true, style: SsChipStyle.tint, onTap: () {}),
              SsFilterChip(label: 'Filtro', style: SsChipStyle.add, onTap: () {}),
            ],
          ),
          gap,
          const Wrap(
            spacing: SsSpacing.xs,
            runSpacing: SsSpacing.xs,
            children: [
              SsBadge('Paga', tone: SsTone.success),
              SsBadge('Vence hoje', tone: SsTone.warning),
              SsBadge('Vencida', tone: SsTone.danger),
              SsBadge('Aberta', tone: SsTone.accent),
              SsBadge('Cancelada'),
              SsBadge('Bloqueado', tone: SsTone.dangerOutline),
            ],
          ),
          const SsSectionLabel('Lista'),
          SsCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SsListItem(
                  leading: const SsAvatar.initials('Maria Souza'),
                  title: 'Maria Souza',
                  subtitle: 'Venda #1042 · 14:32',
                  value: Fmt.moeda(189.9),
                  status: const SsBadgeText('Paga', tone: SsTone.success),
                  onTap: () {},
                ),
                SsListItem(
                  leading: const SsAvatar.icon(SsIcons.produto),
                  title: 'Camiseta básica P',
                  subtitle: 'Estoque: 2',
                  subtitleColor: c.warning,
                  value: Fmt.moeda(49.9),
                  accentBar: c.warning,
                  onTap: () {},
                  divider: false,
                ),
              ],
            ),
          ),
          gap,
          SsCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SsNavRow(icon: SsIcons.caixaMenu, label: 'Caixa', info: 'Aberto', infoColor: c.success, onTap: () {}),
                SsNavRow(icon: SsIcons.usuariosPerfis, label: 'Usuários e perfis', locked: true, divider: false, onTap: () {}),
              ],
            ),
          ),
          const SsSectionLabel('Indicadores'),
          // Cartões lado a lado com a mesma altura.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SsKpiCard(
                    label: 'Vendas hoje',
                    value: Fmt.moeda(3480),
                    delta: const SsDelta(8.2),
                    spark: const [3, 5, 4, 7, 6, 9],
                  ),
                ),
                const SizedBox(width: SsSpacing.sm),
                Expanded(
                  child: SsKpiCard(label: 'A pagar', value: Fmt.moeda(1210), delta: const SsDelta(-4, goodWhenDown: true)),
                ),
              ],
            ),
          ),
          gap,
          const SsCard(
            child: SsBarChart(
              showValues: true,
              bars: [SsBar('Seg', 820), SsBar('Ter', 1140), SsBar('Qua', 640), SsBar('Qui', 1480), SsBar('Sex', 990)],
            ),
          ),
          const SsSectionLabel('Estados'),
          const SsStepper(labels: ['Período', 'Prévia', 'Pronto'], current: 1),
          gap,
          const Row(
            children: [
              SsCashStatus(aberto: true, detail: '08:12'),
              SizedBox(width: SsSpacing.xs),
              SsCashStatus(aberto: false),
            ],
          ),
          gap,
          const SsCard(padding: EdgeInsets.zero, child: SsSkeletonList(count: 2)),
          gap,
          SsCard(
            child: SsEmptyState(
              icon: SsIcons.produto,
              title: 'Nenhum produto',
              message: 'Cadastre o primeiro para vender.',
              actionLabel: 'Novo produto',
              onAction: () {},
            ),
          ),
          gap,
          SsCard(child: SsErrorState(onRetry: () {})),
          const SsSectionLabel('Sobreposições'),
          SsButton.secondary(
            label: 'Confirmação',
            onPressed: () => showSsConfirm(
              context,
              title: 'Cancelar venda?',
              message: 'O estoque volta e os pagamentos são estornados.',
              confirmLabel: 'Cancelar venda',
            ),
          ),
          gap,
          SsButton.secondary(
            label: 'Bloqueio',
            onPressed: () => showSsBlocked(
              context,
              title: 'Não dá para excluir',
              message: 'Há 12 produtos nesta categoria.',
              actionLabel: 'Ver produtos',
              onAction: () {},
            ),
          ),
          gap,
          SsButton.secondary(
            label: 'Opções',
            onPressed: () =>
                showSsOptions<String>(context, title: 'Ordenar por', options: const [SsOption('nome', 'Nome'), SsOption('preco', 'Preço')]),
          ),
          gap,
          SsButton.secondary(
            label: 'Toast',
            onPressed: () => showSsToast(context, '+1 Camiseta básica P', actionLabel: 'Desfazer', onAction: () {}),
          ),
        ],
      ),
    );
  }
}
