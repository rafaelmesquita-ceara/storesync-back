import 'package:flutter/material.dart';

import '../../../core/format/formatters.dart';
import '../../../ui/ui.dart';
import '../data/venda_resumo.dart';

extension StatusVendaTom on StatusVenda {
  SsTone get tom => switch (this) {
        StatusVenda.aberta => SsTone.accent,
        StatusVenda.finalizada => SsTone.success,
        StatusVenda.cancelada => SsTone.danger,
      };
}

/// Linha de venda: cliente, "#ref · hora · formas", valor e status.
class VendaTile extends StatelessWidget {
  const VendaTile({super.key, required this.venda, this.onTap, this.divider = true, this.mostrarData = false});

  final VendaResumo venda;
  final VoidCallback? onTap;
  final bool divider;

  /// Data relativa no lugar da hora (listas de vários dias).
  final bool mostrarData;

  @override
  Widget build(BuildContext context) {
    final v = venda;
    final quando = mostrarData ? '${Fmt.dataRelativa(v.data)} ${Fmt.hora(v.data)}' : Fmt.hora(v.data);
    final detalhe = (v.formas?.isNotEmpty ?? false) ? v.formas : v.itensTexto;
    return SsListItem(
      leading: v.cliente == null ? const SsAvatar.icon(SsIcons.pessoa) : SsAvatar.initials(v.cliente!),
      title: v.nomeCliente,
      subtitle: ['#${v.referencia}', quando, ?detalhe].join(' · '),
      value: Fmt.moeda(v.total),
      riscado: v.status == StatusVenda.cancelada,
      status: SsBadgeText(v.status.rotulo, tone: v.status.tom),
      onTap: onTap,
      divider: divider,
    );
  }
}
