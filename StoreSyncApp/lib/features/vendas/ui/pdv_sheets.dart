import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_error.dart';
import '../../../core/format/formatters.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../../clientes/data/cliente_resumo.dart';
import '../data/venda.dart';

/// Desconto e acréscimo em R$ (do item ou da venda toda).
///
/// [aplicar] recebe (desconto, acréscimo) e devolve o erro a mostrar, ou nulo se aplicou.
Future<void> showDescontoSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required double desconto,
  required double acrescimo,
  required String? Function(double desconto, double acrescimo) aplicar,
}) =>
    showSsSheet<void>(
      context,
      title: title,
      subtitle: subtitle,
      builder: (_) => _DescontoForm(desconto: desconto, acrescimo: acrescimo, aplicar: aplicar),
    );

class _DescontoForm extends StatefulWidget {
  const _DescontoForm({required this.desconto, required this.acrescimo, required this.aplicar});
  final double desconto;
  final double acrescimo;
  final String? Function(double desconto, double acrescimo) aplicar;

  @override
  State<_DescontoForm> createState() => _DescontoFormState();
}

class _DescontoFormState extends State<_DescontoForm> {
  late double? _desconto = widget.desconto > 0 ? widget.desconto : null;
  late double? _acrescimo = widget.acrescimo > 0 ? widget.acrescimo : null;
  String? _erro;

  void _aplicar() {
    final erro = widget.aplicar(_desconto ?? 0, _acrescimo ?? 0);
    if (erro != null) {
      setState(() => _erro = erro);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SsMoneyField(
                label: 'Desconto',
                value: _desconto,
                autofocus: true,
                errorText: _erro,
                onChanged: (v) => setState(() {
                  _desconto = v;
                  _erro = null;
                }),
              ),
            ),
            const SizedBox(width: SsSpacing.sm),
            Expanded(
              child: SsMoneyField(
                label: 'Acréscimo',
                value: _acrescimo,
                onChanged: (v) => setState(() {
                  _acrescimo = v;
                  _erro = null;
                }),
                onSubmitted: _aplicar,
              ),
            ),
          ],
        ),
        const SizedBox(height: SsSpacing.lg),
        SsButton.primary(label: 'Aplicar', onPressed: _aplicar),
        if (widget.desconto > 0 || widget.acrescimo > 0) ...[
          const SizedBox(height: SsSpacing.xs),
          SsButton.ghost(
            label: 'Tirar desconto e acréscimo',
            onPressed: () {
              if (widget.aplicar(0, 0) == null) Navigator.of(context).pop();
            },
          ),
        ],
      ],
    );
  }
}

/// Escolher o cliente da venda. Bloqueado aparece com aviso e não pode ser escolhido.
///
/// Devolve o cliente escolhido; [ClienteSheetResultado.consumidor] tira o cliente.
Future<ClienteSheetResultado?> showClienteSheet(BuildContext context, {required bool temCliente}) =>
    showSsSheet<ClienteSheetResultado>(
      context,
      title: 'Cliente da venda',
      subtitle: 'Opcional. Bloqueados não podem comprar.',
      builder: (_) => _ClienteBusca(temCliente: temCliente),
    );

class ClienteSheetResultado {
  const ClienteSheetResultado(this.cliente);
  static const consumidor = ClienteSheetResultado(null);
  final ClienteResumo? cliente;
}

final _clientesVendaProvider =
    FutureProvider.autoDispose.family<List<ClienteResumo>, String>((ref, busca) => ref.watch(vendasApiProvider).clientes(busca));

class _ClienteBusca extends ConsumerStatefulWidget {
  const _ClienteBusca({required this.temCliente});
  final bool temCliente;

  @override
  ConsumerState<_ClienteBusca> createState() => _ClienteBuscaState();
}

class _ClienteBuscaState extends ConsumerState<_ClienteBusca> {
  String _busca = '';

  Future<void> _escolher(ClienteResumo cli) async {
    if (cli.status == StatusCliente.bloqueado) {
      await showSsBlocked(
        context,
        title: 'Cliente bloqueado',
        message: 'O cliente ${cli.nome} está bloqueado e não pode ser vinculado a vendas. Libere o cadastro dele em Clientes ou siga sem cliente.',
      );
      return;
    }
    Navigator.of(context).pop(ClienteSheetResultado(cli));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final lista = ref.watch(_clientesVendaProvider(_busca));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SsSearchField(hint: 'Nome, CPF/CNPJ ou telefone', onChanged: (s) => setState(() => _busca = s)),
        const SizedBox(height: SsSpacing.xs),
        if (widget.temCliente)
          SsListItem(
            leading: const SsAvatar.icon(SsIcons.pessoa),
            title: 'Sem cliente (Consumidor)',
            onTap: () => Navigator.of(context).pop(ClienteSheetResultado.consumidor),
          ),
        switch (lista) {
          AsyncData(:final value) when value.isEmpty => Padding(
              padding: const EdgeInsets.symmetric(vertical: SsSpacing.lg),
              child: Text(
                _busca.isEmpty ? 'Nenhum cliente cadastrado.' : 'Nenhum cliente encontrado para "$_busca".',
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(color: c.textMuted),
              ),
            ),
          AsyncData(:final value) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final cli in value)
                  SsListItem(
                    leading: SsAvatar.initials(cli.nome),
                    title: cli.nome,
                    subtitle: [
                      if (cli.documento != null) Fmt.documento(cli.documento),
                      if (cli.telefone != null) Fmt.telefone(cli.telefone),
                    ].join(' · ').let((s) => s.isEmpty ? null : s),
                    trailing: cli.status == StatusCliente.bloqueado ? const SsBadge('Bloqueado', tone: SsTone.danger) : null,
                    onTap: () => _escolher(cli),
                  ),
              ],
            ),
          AsyncError(:final error) => Padding(
              padding: const EdgeInsets.symmetric(vertical: SsSpacing.md),
              child: SsErrorState(
                error: error is ApiError ? error : null,
                onRetry: () => ref.invalidate(_clientesVendaProvider(_busca)),
              ),
            ),
          _ => const SsSkeletonList(count: 3),
        },
      ],
    );
  }
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
