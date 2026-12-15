import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/api/api_error.dart';
import '../../../core/format/formatters.dart';
import '../../../core/providers.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../../produtos/data/produto_resumo.dart';
import '../data/venda.dart';
import '../pdv/rascunho.dart';
import '../pdv/rascunho_controller.dart';

final _produtosVendaProvider =
    FutureProvider.autoDispose.family<List<ProdutoResumo>, String>((ref, busca) => ref.watch(vendasApiProvider).produtos(busca));

/// Adicionar produto ao carrinho (`PDV-Adicionar`): busca por nome/código e, no celular,
/// leitura pela câmera. Cada toque no "+" entra uma unidade, com toast e Desfazer.
class AdicionarProdutoPage extends ConsumerStatefulWidget {
  const AdicionarProdutoPage({super.key, this.camera = false});

  /// Abre com a câmera ligada (botão de leitura do carrinho).
  final bool camera;

  @override
  ConsumerState<AdicionarProdutoPage> createState() => _AdicionarProdutoPageState();
}

class _AdicionarProdutoPageState extends ConsumerState<AdicionarProdutoPage> {
  String _busca = '';
  late bool _camera = widget.camera;

  RascunhoController get _ctrl => ref.read(rascunhoProvider.notifier);

  void _adicionar(ProdutoResumo p) {
    if (ref.read(rascunhoProvider) == null) return;
    final r = _ctrl.adicionar(p);
    if (r.adicionado) {
      showSsToast(
        context,
        '+1 ${p.nome} · agora ${r.quantidade}',
        actionLabel: 'Desfazer',
        onAction: () => _ctrl.desfazerAdicao(p.id),
      );
    } else {
      showSsToast(context, '${p.nome}: ${r.motivo}', tone: SsToastTone.info);
    }
  }

  /// Código lido pela câmera: entra direto se achar exatamente esse código.
  Future<void> _lido(String codigo) async {
    try {
      final achados = await ref.read(vendasApiProvider).produtos(codigo, limit: 5);
      if (!mounted) return;
      final p = achados.where((p) => p.codigo == codigo).firstOrNull ?? (achados.length == 1 ? achados.single : null);
      if (p == null) {
        showSsToast(context, 'Nenhum produto com o código $codigo', tone: SsToastTone.error);
      } else {
        _adicionar(p);
      }
    } on ApiError catch (e) {
      if (mounted) showSsToast(context, e.message, tone: SsToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final leitor = ref.watch(leitorCodigoProvider);
    final r = ref.watch(rascunhoProvider);
    final limite = ref.watch(limiteEstoqueBaixoProvider).value ?? 0;
    final produtos = ref.watch(_produtosVendaProvider(_busca));
    final n = r?.quantidadeItens ?? 0;

    return Scaffold(
      appBar: SsTopBar(
        title: 'Adicionar produto',
        actions: [
          if (leitor)
            SsIconButton(
              icon: SsIcons.codigoBarras,
              label: _camera ? 'Desligar câmera' : 'Ler código de barras',
              size: 44,
              color: _camera ? c.accent : null,
              onPressed: () => setState(() => _camera = !_camera),
            ),
          const SizedBox(width: SsSpacing.xs),
        ],
      ),
      body: Column(
        children: [
          if (leitor && _camera) _Camera(onLido: _lido),
          Padding(
            padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.xs, SsSpacing.md, SsSpacing.xs),
            child: SsSearchField(
              hint: 'Nome ou código',
              autofocus: !_camera,
              onChanged: (s) => setState(() => _busca = s),
              onSubmitted: (s) {
                final lista = ref.read(_produtosVendaProvider(_busca)).value;
                if (lista != null && lista.length == 1) _adicionar(lista.single);
              },
            ),
          ),
          Expanded(
            child: switch (produtos) {
              AsyncData(:final value) when value.isEmpty => SsEmptyState(
                  icon: SsIcons.produto,
                  title: 'Nenhum produto encontrado',
                  message: _busca.isEmpty ? 'Cadastre produtos para vender.' : 'Confira o nome ou o código digitado.',
                ),
              AsyncData(:final value) => ListView(
                  padding: const EdgeInsets.only(bottom: SsSpacing.lg),
                  children: [
                    for (final p in value)
                      _LinhaProduto(produto: p, noCarrinho: r?.itemDoProduto(p.id), limiteBaixo: limite, onAdicionar: () => _adicionar(p)),
                  ],
                ),
              AsyncError(:final error) => SsErrorState(
                  error: error is ApiError ? error : null,
                  onRetry: () => ref.invalidate(_produtosVendaProvider(_busca)),
                ),
              _ => const SsSkeletonList(count: 5),
            },
          ),
        ],
      ),
      bottomNavigationBar: SsActionBar(
        child: Material(
          color: c.surfaceRaised,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SsRadii.md), side: BorderSide(color: c.borderStrong)),
          child: InkWell(
            customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SsRadii.md)),
            onTap: () => context.canPop() ? context.pop() : context.go('/vendas/nova'),
            child: SizedBox(
              height: 52,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: SsSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Ver carrinho · ${n == 1 ? '1 item' : '$n itens'}', style: t.titleSmall),
                    ),
                    Text(Fmt.moeda(r?.total ?? 0), style: t.titleSmall),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinhaProduto extends StatelessWidget {
  const _LinhaProduto({required this.produto, required this.noCarrinho, required this.limiteBaixo, required this.onAdicionar});
  final ProdutoResumo produto;
  final ItemRascunho? noCarrinho;
  final int limiteBaixo;
  final VoidCallback onAdicionar;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final p = produto;
    final q = noCarrinho?.quantidade ?? 0;
    final limite = p.minimo ?? limiteBaixo;
    final (String sub, Color? cor) = switch (p.estoque) {
      <= 0 => ('Sem estoque · não pode ser vendido', c.danger),
      final e when q >= e => ('Todos os $e no carrinho', c.warning),
      final e when e <= limite => (['$e em estoque · baixo', if (q > 0) '$q no carrinho'].join(' · '), c.warning),
      final e => ([if (q == 0) ?p.codigo, '$e em estoque', if (q > 0) '$q no carrinho'].join(' · '), null),
    };
    final pode = p.estoque > 0 && q < p.estoque;
    return SsListItem(
      title: p.nome,
      subtitle: sub,
      subtitleColor: cor,
      enabled: p.estoque > 0,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(Fmt.moeda(p.preco), style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(width: SsSpacing.sm),
          SsIconButton(
            icon: SsIcons.mais,
            label: 'Adicionar ${p.nome}',
            size: 48,
            fill: pode ? c.accent : null,
            color: pode ? c.onAccent : null,
            onPressed: pode ? onAdicionar : null,
          ),
        ],
      ),
    );
  }
}

/// Visor da câmera com moldura; lê sozinho e ignora o mesmo código repetido por 2 s.
class _Camera extends StatefulWidget {
  const _Camera({required this.onLido});
  final Future<void> Function(String codigo) onLido;

  @override
  State<_Camera> createState() => _CameraState();
}

class _CameraState extends State<_Camera> {
  final _ctrl = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  String? _ultimo;
  DateTime _quando = DateTime(0);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _detect(BarcodeCapture cap) {
    final codigo = cap.barcodes.map((b) => b.rawValue).nonNulls.firstOrNull;
    if (codigo == null) return;
    final agora = DateTime.now();
    if (codigo == _ultimo && agora.difference(_quando) < const Duration(seconds: 2)) return;
    _ultimo = codigo;
    _quando = agora;
    widget.onLido(codigo);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Padding(
      padding: const EdgeInsets.fromLTRB(SsSpacing.md, 0, SsSpacing.md, SsSpacing.xs),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(SsRadii.lg),
        child: SizedBox(
          height: 200,
          child: Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(controller: _ctrl, onDetect: _detect),
              Center(
                child: Container(
                  width: 240,
                  height: 120,
                  decoration: BoxDecoration(
                    border: Border.all(color: c.accent, width: 2),
                    borderRadius: BorderRadius.circular(SsRadii.md),
                  ),
                ),
              ),
              Positioned(
                right: SsSpacing.xs,
                top: SsSpacing.xs,
                child: SsIconButton(icon: SsIcons.lanterna, label: 'Lanterna', size: 40, onPressed: _ctrl.toggleTorch),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
