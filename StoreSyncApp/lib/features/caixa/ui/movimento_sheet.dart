import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_error.dart';
import '../../../core/format/formatters.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../data/caixa.dart';

/// Sangria ou suprimento num bottom sheet (`Caixa-Movimento`). Devolve o tipo registrado.
Future<TipoMovimentacao?> abrirMovimentacao(BuildContext context, Caixa caixa) => showSsSheet<TipoMovimentacao>(
      context,
      title: 'Nova movimentação',
      builder: (_) => MovimentoForm(caixa: caixa),
    );

class MovimentoForm extends ConsumerStatefulWidget {
  const MovimentoForm({super.key, required this.caixa});
  final Caixa caixa;

  @override
  ConsumerState<MovimentoForm> createState() => _MovimentoFormState();
}

class _MovimentoFormState extends ConsumerState<MovimentoForm> {
  TipoMovimentacao _tipo = TipoMovimentacao.sangria;
  double? _valor;
  final _descricao = TextEditingController();
  bool _enviando = false;
  String? _erroValor;
  String? _erroDescricao;
  String? _erro;

  @override
  void dispose() {
    _descricao.dispose();
    super.dispose();
  }

  double get _esperado => widget.caixa.saldoEsperado ?? 0;
  bool get _sangria => _tipo == TipoMovimentacao.sangria;
  double get _depois => _esperado + (_sangria ? -(_valor ?? 0) : (_valor ?? 0));
  bool get _passa => _sangria && (_valor ?? 0) > _esperado + 0.005;
  bool get _pronto => (_valor ?? 0) > 0 && _descricao.text.trim().isNotEmpty && !_passa;

  Future<void> _registrar() async {
    setState(() {
      _enviando = true;
      _erro = _erroValor = _erroDescricao = null;
    });
    try {
      await ref.read(caixaApiProvider).movimentar(
            widget.caixa.id,
            tipo: _tipo,
            descricao: _descricao.text.trim(),
            valor: _valor!,
          );
      if (mounted) Navigator.of(context).pop(_tipo);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        switch (e.field) {
          case 'valor':
            _erroValor = e.message;
          case 'descricao':
            _erroDescricao = e.message;
          default:
            _erro = e.message;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final valorTxt = Fmt.moeda(_valor ?? 0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SsSegmented<TipoMovimentacao>(
          height: 50,
          destaque: true,
          value: _tipo,
          options: const [
            SsOption(TipoMovimentacao.sangria, 'Sangria', subtitle: 'tirar dinheiro'),
            SsOption(TipoMovimentacao.suprimento, 'Suprimento', subtitle: 'colocar dinheiro'),
          ],
          onChanged: _enviando ? null : (v) => setState(() => _tipo = v),
        ),
        const SizedBox(height: SsSpacing.md),
        SsMoneyField(
          label: 'Valor',
          autofocus: true,
          value: _valor,
          errorText: _erroValor,
          onChanged: (v) => setState(() {
            _valor = v;
            _erroValor = null;
          }),
        ),
        const SizedBox(height: SsSpacing.md),
        SsTextField(
          label: 'Descrição (obrigatória)',
          controller: _descricao,
          hint: _sangria ? 'Ex.: depósito no banco' : 'Ex.: moedas para troco',
          errorText: _erroDescricao,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() => _erroDescricao = null),
        ),
        const SizedBox(height: SsSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: SsSpacing.md, vertical: 14),
          decoration: BoxDecoration(color: c.surfaceSunken, borderRadius: BorderRadius.circular(SsRadii.lg)),
          child: Row(
            children: [
              Expanded(child: Text('Dinheiro esperado', style: t.bodyMedium?.copyWith(color: c.textSecondary))),
              Text('${Fmt.valor(_esperado)} →', style: t.bodyMedium?.copyWith(color: c.textMuted)),
              const SizedBox(width: SsSpacing.xxs),
              Text(Fmt.valor(_depois), style: t.titleSmall?.copyWith(color: _passa ? c.danger : c.textPrimary)),
            ],
          ),
        ),
        if (_passa) ...[
          const SizedBox(height: SsSpacing.xs),
          Text('A sangria passa do dinheiro esperado na gaveta.', style: t.bodySmall?.copyWith(color: c.danger)),
        ],
        if (_erro != null) ...[
          const SizedBox(height: SsSpacing.xs),
          Text(_erro!, style: t.bodySmall?.copyWith(color: c.danger)),
        ],
        const SizedBox(height: SsSpacing.md),
        SsButton.primary(
          label: _sangria ? 'Registrar sangria de $valorTxt' : 'Registrar suprimento de $valorTxt',
          loading: _enviando,
          onPressed: _pronto ? _registrar : null,
        ),
      ],
    );
  }
}
