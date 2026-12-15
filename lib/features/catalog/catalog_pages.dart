import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/config/app_controller.dart';
import '../../data/catalog_repository.dart';
import '../../data/models.dart';
import '../../shared/widgets.dart';

class DealsPage extends StatelessWidget {
  const DealsPage({super.key});

  @override
  Widget build(BuildContext context) => const ProductFeed();
}

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = AppScope.of(context).catalog!;
    return AsyncView<List<Category>>(
      source: catalog,
      load: catalog.categories,
      isEmpty: (items) => items.isEmpty,
      builder: (context, items) => ListView.builder(
        itemCount: items.length,
        itemBuilder: (_, i) => ListTile(
          leading: SizedBox.square(
            dimension: 44,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AppImage(items[i].image),
            ),
          ),
          title: Text(items[i].name),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openCategory(context, items[i].id, items[i].name),
        ),
      ),
    );
  }
}

void openCategory(BuildContext context, String id, String name) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => Scaffold(
      appBar: AppBar(title: Text(name)),
      body: ProductFeed(category: id),
    ),
  ));
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'Search products',
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: (v) => setState(() => _query = v.trim()),
            ),
          ),
          Expanded(
            child: _query.isEmpty
                ? const Center(child: Text('Type a product name and search'))
                : ProductFeed(key: ValueKey(_query), query: _query),
          ),
        ],
      );
}

/// Product list. How it pages is set in admin:
/// scroll = loads more as you scroll, button = "Load more" button,
/// pages = one page at a time with Previous / Next.
class ProductFeed extends StatefulWidget {
  const ProductFeed({super.key, this.category = '', this.query = ''});
  final String category, query;

  @override
  State<ProductFeed> createState() => _ProductFeedState();
}

class _ProductFeedState extends State<ProductFeed> {
  CatalogRepository? _catalog;
  CatalogConfig? _view;
  final List<Product> _items = [];
  final _scroll = ScrollController();
  int _page = 1; // next page to load (scroll/button) or current page (pages)
  int _run = 0;
  bool _loading = false;
  bool _done = false;
  Object? _error;

  bool get _paged => _view!.pagination == 'pages';
  bool get _auto => _view!.pagination == 'scroll';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    final view = app.config!.catalogView;
    final changed = !identical(app.catalog, _catalog) ||
        _view == null ||
        view.pagination != _view!.pagination ||
        view.pageSize != _view!.pageSize;
    _catalog = app.catalog;
    _view = view;
    if (changed) _reset();
  }

  Future<void> _reset() {
    _run++;
    _items.clear();
    _page = 1;
    _loading = false;
    _done = false;
    return _load();
  }

  /// Loads [_page]. In "pages" mode it replaces the list, otherwise it adds.
  Future<void> _load() async {
    if (_loading || _done) return;
    final run = _run;
    final size = _view!.pageSize;
    _loading = true;
    _error = null;
    if (mounted) setState(() {});
    try {
      final next = await _catalog!.products(
          category: widget.category,
          query: widget.query,
          page: _page,
          limit: size);
      if (!mounted || run != _run) return;
      setState(() {
        if (_paged) _items.clear();
        _items.addAll(next);
        _done = next.length < size;
        if (!_paged) _page++;
        _loading = false;
      });
      if (_paged && _scroll.hasClients) _scroll.jumpTo(0);
    } catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _go(int page) {
    _page = page;
    _done = false;
    _load();
  }

  Widget _footer() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) return ErrorRetry(error: _error!, onRetry: _load);
    if (_items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No products found')),
      );
    }
    if (_paged) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton(
              onPressed: _page > 1 ? () => _go(_page - 1) : null,
              child: const Text('Previous'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Page $_page'),
            ),
            OutlinedButton(
              onPressed: _done ? null : () => _go(_page + 1),
              child: const Text('Next'),
            ),
          ],
        ),
      );
    }
    if (_done) return const SizedBox(height: 24);
    if (_auto) return const SizedBox(height: 24);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: AppButton('Load more', onPressed: _load),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) {
          if (_auto && n.metrics.extentAfter < 400 && _error == null) _load();
          return false;
        },
        child: RefreshIndicator(
          onRefresh: _reset,
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              ProductSliver(_items),
              SliverToBoxAdapter(child: _footer()),
            ],
          ),
        ),
      );
}
