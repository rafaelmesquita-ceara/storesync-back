import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/format/formatters.dart';
import '../core/format/masks.dart';
import '../core/platform.dart';
import '../theme/ss_theme.dart';
import 'chips.dart';
import 'icons.dart';
import 'overlays.dart';

/// Opção de seleção (select, segmentado).
@immutable
class SsOption<T> {
  const SsOption(this.value, this.label, {this.subtitle, this.enabled = true});
  final T value;
  final String label;
  final String? subtitle;
  final bool enabled;
}

/// Rótulo acima do campo: `danger` com erro, dourado com foco.
class _Label extends StatelessWidget {
  const _Label(this.text, {required this.error, required this.focused});
  final String text;
  final bool error;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final cor = error ? c.danger : (focused ? c.accent : c.textSecondary);
    return Text(text, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: cor));
  }
}

/// Caixa de 52 px com borda e anel de foco (3 px a 24% do dourado).
class _Box extends StatelessWidget {
  const _Box({required this.child, required this.focused, required this.error, this.enabled = true});
  final Widget child;
  final bool focused;
  final bool error;
  final bool enabled;
  static const height = 52.0;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final borda = error ? c.danger : (focused ? c.accent : c.border);
    return AnimatedContainer(
      duration: SsMotion.fast,
      constraints: const BoxConstraints(minHeight: height),
      decoration: BoxDecoration(
        color: enabled ? c.bg : c.surfaceSunken,
        borderRadius: SsRadii.field,
        border: Border.all(color: borda),
        boxShadow: focused && !error
            ? [BoxShadow(color: c.accent.withValues(alpha: SsBorders.focusRingOpacity), spreadRadius: SsBorders.focusRingWidth)]
            : null,
      ),
      child: child,
    );
  }
}

class _FieldColumn extends StatelessWidget {
  const _FieldColumn({this.label, required this.box, this.errorText, this.helperText});
  final Widget? label;
  final Widget box;
  final String? errorText;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[label!, const SizedBox(height: 6)],
        box,
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Text(errorText!, style: t.bodySmall?.copyWith(color: c.danger)),
        ] else if (helperText != null) ...[
          const SizedBox(height: 6),
          Text(helperText!, style: t.bodySmall?.copyWith(color: c.textMuted)),
        ],
      ],
    );
  }
}

/// Campo de texto: rótulo acima (não flutuante), 52 px, erro embaixo.
class SsTextField extends StatefulWidget {
  const SsTextField({
    super.key,
    this.label,
    this.controller,
    this.initialValue,
    this.hint,
    this.errorText,
    this.helperText,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.obscureText = false,
    this.enabled = true,
    this.autofocus = false,
    this.focusNode,
    this.prefix,
    this.suffix,
    this.textAlign = TextAlign.start,
    this.style,
    this.maxLines = 1,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
  });

  final String? label;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hint;
  final String? errorText;
  final String? helperText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool obscureText;
  final bool enabled;
  final bool autofocus;
  final FocusNode? focusNode;
  final Widget? prefix;
  final Widget? suffix;
  final TextAlign textAlign;
  final TextStyle? style;
  final int maxLines;
  final int? maxLength;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;

  @override
  State<SsTextField> createState() => _SsTextFieldState();
}

class _SsTextFieldState extends State<SsTextField> {
  FocusNode? _own;
  TextEditingController? _ownCtrl;
  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());
  TextEditingController get _ctrl => widget.controller ?? (_ownCtrl ??= TextEditingController(text: widget.initialValue));

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _own?.dispose();
    _ownCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final erro = widget.errorText != null;
    final foco = _focus.hasFocus;

    final campo = TextField(
      controller: _ctrl,
      focusNode: _focus,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      keyboardType: widget.keyboardType,
      inputFormatters: widget.inputFormatters,
      textInputAction: widget.textInputAction,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      obscureText: widget.obscureText,
      textAlign: widget.textAlign,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      textCapitalization: widget.textCapitalization,
      autofillHints: widget.autofillHints,
      cursorColor: c.accent,
      style: widget.style ?? t.bodyLarge?.copyWith(color: widget.enabled ? c.textPrimary : c.textSecondary),
      decoration: InputDecoration(
        isDense: true,
        filled: false,
        hintText: widget.hint,
        hintStyle: t.bodyLarge?.copyWith(color: c.textMuted),
        counterText: '',
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        contentPadding: EdgeInsets.symmetric(vertical: widget.maxLines > 1 ? 14 : 15),
      ),
    );

    return _FieldColumn(
      label: widget.label == null ? null : _Label(widget.label!, error: erro, focused: foco),
      errorText: widget.errorText,
      helperText: widget.helperText,
      box: _Box(
        focused: foco,
        error: erro,
        enabled: widget.enabled,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: SsSpacing.md),
          child: Row(
            children: [
              if (widget.prefix != null) ...[widget.prefix!, const SizedBox(width: SsSpacing.xs)],
              Expanded(child: campo),
              if (widget.suffix != null) ...[const SizedBox(width: SsSpacing.xs), widget.suffix!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Valor em R$: prefixo, alinhado à direita, teclado decimal, máscara 1.234,56.
class SsMoneyField extends StatefulWidget {
  const SsMoneyField({super.key, this.label, this.value, this.onChanged, this.errorText, this.helperText, this.autofocus = false, this.enabled = true, this.hint = '0,00', this.controller, this.onSubmitted});

  final String? label;
  final double? value;
  final ValueChanged<double?>? onChanged;
  final String? errorText;
  final String? helperText;
  final bool autofocus;
  final bool enabled;
  final String hint;
  final TextEditingController? controller;
  final VoidCallback? onSubmitted;

  @override
  State<SsMoneyField> createState() => _SsMoneyFieldState();
}

class _SsMoneyFieldState extends State<SsMoneyField> {
  late final TextEditingController _ctrl =
      widget.controller ?? TextEditingController(text: widget.value == null ? '' : MoneyMask.format(widget.value!));

  @override
  void didUpdateWidget(SsMoneyField old) {
    super.didUpdateWidget(old);
    // Valor trocado por fora (ex.: atalho "Restante").
    if (widget.value != old.value && widget.value != MoneyMask.parse(_ctrl.text)) {
      final novo = widget.value == null ? '' : MoneyMask.format(widget.value!);
      _ctrl.value = TextEditingValue(text: novo, selection: TextSelection.collapsed(offset: novo.length));
    }
  }

  @override
  void dispose() {
    if (widget.controller == null) _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return SsTextField(
      label: widget.label,
      controller: _ctrl,
      hint: widget.hint,
      errorText: widget.errorText,
      helperText: widget.helperText,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [MoneyMask()],
      textAlign: TextAlign.right,
      textInputAction: TextInputAction.done,
      onSubmitted: widget.onSubmitted == null ? null : (_) => widget.onSubmitted!(),
      style: t.titleLarge?.copyWith(fontSize: 18, color: c.textPrimary),
      prefix: Text('R\$', style: t.bodyLarge?.copyWith(color: c.textMuted, fontWeight: FontWeight.w600)),
      onChanged: (s) => widget.onChanged?.call(MoneyMask.parse(s)),
    );
  }
}

/// CPF/CNPJ com máscara e alternância PF/PJ.
class SsDocumentField extends StatefulWidget {
  const SsDocumentField({super.key, this.label, this.controller, this.initialValue, this.onChanged, this.errorText, this.pessoaInicial});

  final String? label;
  final TextEditingController? controller;
  final String? initialValue;

  /// Devolve só os dígitos.
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final Pessoa? pessoaInicial;

  @override
  State<SsDocumentField> createState() => _SsDocumentFieldState();
}

class _SsDocumentFieldState extends State<SsDocumentField> {
  late final TextEditingController _ctrl =
      widget.controller ?? TextEditingController(text: Fmt.documento(widget.initialValue));
  late Pessoa _pessoa = widget.pessoaInicial ??
      (Fmt.digitos(widget.initialValue ?? widget.controller?.text).length > 11 ? Pessoa.juridica : Pessoa.fisica);

  @override
  void dispose() {
    if (widget.controller == null) _ctrl.dispose();
    super.dispose();
  }

  void _troca(Pessoa p) {
    setState(() => _pessoa = p);
    final d = Fmt.digitos(_ctrl.text);
    final r = DocumentoMask(pessoa: p).formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: d));
    _ctrl.value = r;
    widget.onChanged?.call(Fmt.digitos(r.text));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SsSegmented<Pessoa>(
          height: 36,
          options: const [SsOption(Pessoa.fisica, 'Pessoa física · CPF'), SsOption(Pessoa.juridica, 'Pessoa jurídica · CNPJ')],
          value: _pessoa,
          onChanged: _troca,
        ),
        const SizedBox(height: SsSpacing.sm),
        SsTextField(
          label: widget.label,
          controller: _ctrl,
          hint: _pessoa == Pessoa.fisica ? '000.000.000-00' : '00.000.000/0000-00',
          errorText: widget.errorText,
          keyboardType: TextInputType.number,
          inputFormatters: [DocumentoMask(pessoa: _pessoa)],
          onChanged: (s) => widget.onChanged?.call(Fmt.digitos(s)),
        ),
      ],
    );
  }
}

/// Botão com aparência de campo (select e data).
class _FieldButton extends StatelessWidget {
  const _FieldButton({required this.text, required this.placeholder, required this.icon, required this.onTap, required this.error});
  final String? text;
  final String placeholder;
  final SsIconData icon;
  final VoidCallback? onTap;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return _Box(
      focused: false,
      error: error,
      enabled: onTap != null,
      child: InkWell(
        borderRadius: SsRadii.field,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text ?? placeholder,
                  style: t.bodyLarge?.copyWith(color: text == null ? c.textMuted : c.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SsIcon(icon, size: icon == SsIcons.abrir ? 16 : 18, color: c.textSecondary, strokeWidth: 1.6),
            ],
          ),
        ),
      ),
    );
  }
}

/// Seleção que abre um bottom sheet com as opções.
class SsSelectField<T> extends StatelessWidget {
  const SsSelectField({super.key, this.label, required this.value, required this.options, required this.onChanged, this.hint = 'Selecione', this.errorText, this.sheetTitle, this.enabled = true});

  final String? label;
  final T? value;
  final List<SsOption<T>> options;
  final ValueChanged<T>? onChanged;
  final String hint;
  final String? errorText;
  final String? sheetTitle;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    String? atual;
    for (final o in options) {
      if (o.value == value) atual = o.label;
    }
    return _FieldColumn(
      label: label == null ? null : _Label(label!, error: errorText != null, focused: false),
      errorText: errorText,
      box: _FieldButton(
        text: atual,
        placeholder: hint,
        icon: SsIcons.abrir,
        error: errorText != null,
        onTap: !enabled || onChanged == null
            ? null
            : () async {
                final r = await showSsOptions<T>(context, title: sheetTitle ?? label ?? hint, options: options, selected: value);
                if (r != null) onChanged!(r.value);
              },
      ),
    );
  }
}

/// Data (abre o calendário do sistema em pt-BR).
class SsDateField extends StatelessWidget {
  const SsDateField({super.key, this.label, required this.value, required this.onChanged, this.hint = 'dd/mm/aaaa', this.errorText, this.firstDate, this.lastDate});

  final String? label;
  final DateTime? value;
  final ValueChanged<DateTime>? onChanged;
  final String hint;
  final String? errorText;
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  Widget build(BuildContext context) {
    return _FieldColumn(
      label: label == null ? null : _Label(label!, error: errorText != null, focused: false),
      errorText: errorText,
      box: _FieldButton(
        text: value == null ? null : Fmt.data(value!),
        placeholder: hint,
        icon: SsIcons.calendario,
        error: errorText != null,
        onTap: onChanged == null
            ? null
            : () async {
                final hoje = DateTime.now();
                final r = await showDatePicker(
                  context: context,
                  initialDate: value ?? hoje,
                  firstDate: firstDate ?? DateTime(hoje.year - 10),
                  lastDate: lastDate ?? DateTime(hoje.year + 10),
                  locale: const Locale('pt', 'BR'),
                );
                if (r != null) onChanged!(r);
              },
      ),
    );
  }
}

/// Busca de lista: espera parar de digitar (300 ms); botão de câmera opcional.
class SsSearchField extends StatefulWidget {
  const SsSearchField({super.key, this.hint = 'Buscar', required this.onChanged, this.onScan, this.controller, this.autofocus = false, this.focusNode, this.onSubmitted, this.debounce = const Duration(milliseconds: 300)});

  final String hint;
  final ValueChanged<String> onChanged;

  /// Leitura por câmera; some quando nulo ou quando o aparelho não tem leitor.
  final VoidCallback? onScan;
  final TextEditingController? controller;
  final bool autofocus;
  final FocusNode? focusNode;
  final ValueChanged<String>? onSubmitted;
  final Duration debounce;

  @override
  State<SsSearchField> createState() => _SsSearchFieldState();
}

class _SsSearchFieldState extends State<SsSearchField> {
  late final TextEditingController _ctrl = widget.controller ?? TextEditingController();
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    if (widget.controller == null) _ctrl.dispose();
    super.dispose();
  }

  void _changed(String s) {
    setState(() {});
    _timer?.cancel();
    _timer = Timer(widget.debounce, () => widget.onChanged(s.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final scan = widget.onScan != null && Plataforma.temLeitorCodigo;
    return Container(
      height: 48,
      padding: const EdgeInsets.only(left: 14, right: 6),
      decoration: BoxDecoration(color: c.bg, borderRadius: SsRadii.field, border: Border.all(color: c.border)),
      child: Row(
        children: [
          SsIcon(SsIcons.buscar, size: 18, color: c.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _ctrl,
              focusNode: widget.focusNode,
              autofocus: widget.autofocus,
              onChanged: _changed,
              onSubmitted: (s) {
                _timer?.cancel();
                widget.onChanged(s.trim());
                widget.onSubmitted?.call(s.trim());
              },
              textInputAction: TextInputAction.search,
              cursorColor: c.accent,
              style: t.bodyLarge,
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                hintText: widget.hint,
                hintStyle: t.bodyLarge?.copyWith(color: c.textMuted),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_ctrl.text.isNotEmpty)
            _MiniIcon(
              icon: SsIcons.fechar,
              label: 'Limpar busca',
              onTap: () {
                _ctrl.clear();
                _changed('');
              },
            ),
          if (scan) _MiniIcon(icon: SsIcons.codigoBarras, label: 'Ler código de barras', onTap: widget.onScan!),
        ],
      ),
    );
  }
}

class _MiniIcon extends StatelessWidget {
  const _MiniIcon({required this.icon, required this.label, required this.onTap});
  final SsIconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox.square(dimension: 40, child: Center(child: SsIcon(icon, size: 20))),
      ),
    );
  }
}
