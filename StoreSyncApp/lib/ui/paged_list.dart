import 'package:flutter/material.dart';

import '../theme/ss_theme.dart';
import 'paged_controller.dart';
import 'states.dart';

typedef PagedItemBuilder<T> = Widget Function(BuildContext context, T item, int index);

/// Lista paginada padrão (HANDOFF §3.4): cabeçalho fixo (busca + chips), rolagem infinita,
/// puxar para atualizar e os três estados (skeleton, vazio, erro).
///
/// Carrega a primeira página sozinha se o [controller] ainda não carregou.
class SsPagedList<T, F> extends StatefulWidget {
  const SsPagedList({
    super.key,
    required this.controller,
    required this.itemBuilder,
    required this.empty,
    this.header,
    this.footer,
    this.padding = const EdgeInsets.only(bottom: SsSpacing.xl),
    this.loadMoreThreshold = 400,
  });

  final PagedController<T, F> controller;
  final PagedItemBuilder<T> itemBuilder;

  /// Estado vazio (normalmente um [SsEmptyState] com a ação de criar).
  final Widget empty;

  /// Fica fixo acima da lista: busca, chips, resumo.
  final Widget? header;

  /// Rolando junto, depois do último item (ex.: total da lista).
  final Widget? footer;
  final EdgeInsetsGeometry padding;

  /// Distância do fim (px) que dispara a próxima página.
  final double loadMoreThreshold;

  @override
  State<SsPagedList<T, F>> createState() => _SsPagedListState<T, F>();
}

class _SsPagedListState<T, F> extends State<SsPagedList<T, F>> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.ensureLoaded();
    });
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < widget.loadMoreThreshold) {
      widget.controller.loadMore();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?widget.header,
        Expanded(
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) => AnimatedSwitcher(duration: SsMotion.fast, child: _corpo(context, widget.controller.state)),
          ),
        ),
      ],
    );
  }

  Widget _corpo(BuildContext context, PagedState<T> s) {
    final c = widget.controller;
    switch (s.status) {
      case PagedStatus.carregando when s.items.isEmpty:
        return const SingleChildScrollView(
          key: ValueKey('skeleton'),
          physics: NeverScrollableScrollPhysics(),
          child: SsSkeletonList(count: 8),
        );
      case PagedStatus.erro:
        return SsErrorState(key: const ValueKey('erro'), error: s.error, onRetry: c.load);
      case PagedStatus.vazio:
        return RefreshIndicator(
          key: const ValueKey('vazio'),
          onRefresh: c.refresh,
          child: LayoutBuilder(
            builder: (_, b) => SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: b.maxHeight),
                child: Center(child: widget.empty),
              ),
            ),
          ),
        );
      case PagedStatus.carregando:
      case PagedStatus.pronto:
        final extra = (s.hasMore || s.loadMoreError != null) ? 1 : 0;
        final rodape = widget.footer != null ? 1 : 0;
        return RefreshIndicator(
          key: const ValueKey('lista'),
          onRefresh: c.refresh,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: widget.padding,
              itemCount: s.items.length + extra + rodape,
              itemBuilder: (context, i) {
                if (i < s.items.length) return widget.itemBuilder(context, s.items[i], i);
                if (extra == 1 && i == s.items.length) return _MaisItens(state: s, onRetry: c.loadMore);
                return widget.footer!;
              },
            ),
          ),
        );
    }
  }
}

/// Rodapé da rolagem infinita: carregando a próxima página ou falha com "Tentar novamente".
class _MaisItens extends StatelessWidget {
  const _MaisItens({required this.state, required this.onRetry});
  final PagedState<Object?> state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    if (state.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.all(SsSpacing.md),
        child: Center(
          child: TextButton(onPressed: onRetry, child: const Text('Não carregou mais itens · Tentar novamente')),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(SsSpacing.md),
      child: Center(
        child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: c.accent)),
      ),
    );
  }
}
