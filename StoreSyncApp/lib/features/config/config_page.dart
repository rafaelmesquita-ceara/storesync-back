import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_error.dart';
import '../../core/app_info.dart';
import '../../core/auth/session.dart';
import '../../core/format/masks.dart';
import '../../core/providers.dart';
import '../../theme/ss_theme.dart';
import '../../ui/ui.dart';
import '../inicio/data/inicio.dart';
import 'data/loja_settings.dart';
import 'servidor_form.dart';

/// Configurações (`Config`): aparência, servidor, loja (só o Dono), conta e sair.
class ConfigPage extends ConsumerWidget {
  const ConfigPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioProvider);
    if (u == null) return const Scaffold();
    return Scaffold(
      appBar: const SsTopBar(title: 'Configurações'),
      body: ListView(
        key: const Key('config-lista'),
        padding: const EdgeInsets.fromLTRB(SsSpacing.lg, 0, SsSpacing.lg, SsSpacing.x4),
        children: [
          const SsSectionLabel('Aparência', padding: EdgeInsets.only(top: SsSpacing.xs, bottom: SsSpacing.sm)),
          const _Temas(),
          const SsSectionLabel('Servidor'),
          const SsCard(radius: SsRadii.xl, child: ServidorForm()),
          if (u.isAdmin) ...[
            const SsSectionLabel('Loja'),
            const _Loja(),
          ],
          const SsSectionLabel('Conta e app'),
          SsCard(
            padding: EdgeInsets.zero,
            radius: SsRadii.xl,
            child: Column(
              children: [
                SsNavRow(label: 'Alterar minha senha', onTap: () => context.push('/config/senha')),
                const SsNavRow(label: 'Sobre o StoreSync', info: 'versão $versaoApp'),
                SsNavRow(label: 'Conectado como', info: '${u.login} · ${u.perfil}', divider: false),
              ],
            ),
          ),
          const SizedBox(height: SsSpacing.xl),
          SsButton.destructive(label: 'Sair da conta', onPressed: () => ref.read(sessaoProvider.notifier).sair()),
        ],
      ),
    );
  }
}

/// Três cartões com uma miniatura de cada tema.
class _Temas extends ConsumerWidget {
  const _Temas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final atual = ref.watch(themeModeProvider);
    Widget tile(ThemeMode m, String rotulo) => Expanded(
          child: _TemaTile(
            modo: m,
            rotulo: rotulo,
            selecionado: atual == m,
            onTap: () => ref.read(themeModeProvider.notifier).set(m),
          ),
        );
    return Row(
      children: [
        tile(ThemeMode.dark, 'Escuro'),
        const SizedBox(width: SsSpacing.xs + 2),
        tile(ThemeMode.light, 'Claro'),
        const SizedBox(width: SsSpacing.xs + 2),
        tile(ThemeMode.system, 'Sistema'),
      ],
    );
  }
}

class _TemaTile extends StatelessWidget {
  const _TemaTile({required this.modo, required this.rotulo, required this.selecionado, required this.onTap});
  final ThemeMode modo;
  final String rotulo;
  final bool selecionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Semantics(
      selected: selecionado,
      button: true,
      child: SsCard(
        onTap: onTap,
        padding: const EdgeInsets.all(SsSpacing.sm),
        borderColor: selecionado ? c.accent : null,
        child: Column(
          children: [
            AspectRatio(aspectRatio: 2.1, child: _Miniatura(modo: modo)),
            const SizedBox(height: SsSpacing.sm),
            Text(rotulo, style: t.labelLarge?.copyWith(color: selecionado ? c.accent : c.textSecondary)),
          ],
        ),
      ),
    );
  }
}

/// Fundo + barra de texto + pílula dourada, nas cores de cada tema.
class _Miniatura extends StatelessWidget {
  const _Miniatura({required this.modo});
  final ThemeMode modo;

  @override
  Widget build(BuildContext context) {
    const e = SsColors.dark;
    const l = SsColors.light;
    Widget metade(SsColors p, {required bool esquerda, required bool inteira}) => Container(
          decoration: BoxDecoration(
            color: p.bg,
            borderRadius: BorderRadius.horizontal(
              left: esquerda || inteira ? const Radius.circular(SsRadii.sm) : Radius.zero,
              right: !esquerda || inteira ? const Radius.circular(SsRadii.sm) : Radius.zero,
            ),
          ),
        );
    Widget linhas(SsColors p) => Row(
          children: [
            Container(width: 26, height: 7, decoration: BoxDecoration(color: p.textPrimary, borderRadius: BorderRadius.circular(SsRadii.pill))),
            const SizedBox(width: 4),
            Container(width: 12, height: 7, decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(SsRadii.pill))),
          ],
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(SsRadii.sm),
        border: Border.all(color: context.ss.border),
      ),
      child: Stack(
        children: [
          if (modo == ThemeMode.system)
            Row(children: [
              Expanded(child: metade(e, esquerda: true, inteira: false)),
              Expanded(child: metade(l, esquerda: false, inteira: false)),
            ])
          else
            Positioned.fill(child: metade(modo == ThemeMode.light ? l : e, esquerda: true, inteira: true)),
          Positioned(left: 8, bottom: 8, child: linhas(modo == ThemeMode.light ? l : e)),
        ],
      ),
    );
  }
}

/// Meta diária da loja e estoque baixo padrão (`/api/settings`).
class _Loja extends ConsumerStatefulWidget {
  const _Loja();

  @override
  ConsumerState<_Loja> createState() => _LojaState();
}

class _LojaState extends ConsumerState<_Loja> {
  final _estoque = TextEditingController();
  double? _meta;
  bool _carregado = false;
  bool _salvando = false;
  String? _erroMeta;
  String? _erroEstoque;

  @override
  void dispose() {
    _estoque.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() {
      _salvando = true;
      _erroMeta = null;
      _erroEstoque = null;
    });
    try {
      final s = LojaSettings(metaDiaria: (_meta ?? 0) > 0 ? _meta : null, estoqueBaixo: int.tryParse(_estoque.text) ?? 0);
      await salvarLojaSettings(ref.read(apiClientProvider), s);
      ref.invalidate(inicioProvider);
      if (mounted) showSsToast(context, 'Dados da loja salvos.');
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        switch (e.field) {
          case 'metaDiariaLoja':
            _erroMeta = e.message;
          case 'estoqueLimiteBaixo':
            _erroEstoque = e.message;
          default:
            showSsToast(context, e.message, tone: SsToastTone.error);
        }
      });
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dados = ref.watch(lojaSettingsProvider);
    if (dados case AsyncData(:final value) when !_carregado) {
      _carregado = true;
      _meta = value.metaDiaria;
      _estoque.text = '${value.estoqueBaixo}';
    }
    return SsCard(
      radius: SsRadii.xl,
      child: switch (dados) {
        AsyncError(:final error) => SsErrorState(
            error: error is ApiError ? error : null,
            onRetry: () => ref.invalidate(lojaSettingsProvider),
          ),
        AsyncData() => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SsMoneyField(
                label: 'Meta de vendas do dia',
                value: _meta,
                errorText: _erroMeta,
                helperText: 'Aparece no Início. Deixe zerado para não usar meta.',
                onChanged: (v) => _meta = v,
              ),
              const SizedBox(height: SsSpacing.md),
              SsTextField(
                key: const Key('loja-estoque'),
                label: 'Estoque baixo padrão',
                controller: _estoque,
                errorText: _erroEstoque,
                keyboardType: TextInputType.number,
                inputFormatters: [DigitosMask(max: 6)],
                helperText: 'Produto sem mínimo próprio entra em "acabando" com até esta quantidade.',
              ),
              const SizedBox(height: SsSpacing.md),
              SsButton.secondary(label: 'Salvar dados da loja', loading: _salvando, onPressed: _salvando ? null : _salvar),
            ],
          ),
        _ => const SsSkeletonBox(height: 200),
      },
    );
  }
}
