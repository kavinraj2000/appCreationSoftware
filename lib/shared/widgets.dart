import 'package:flutter/material.dart';

import '../core/config/app_controller.dart';
import '../data/models.dart';
import '../features/catalog/product_page.dart';

class AppImage extends StatelessWidget {
  const AppImage(this.url, {super.key, this.fit = BoxFit.cover});
  final String url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.image_outlined, color: scheme.onSurfaceVariant),
      ),
    );
    if (url.isEmpty) return placeholder;
    return Image.network(url,
        fit: fit, errorBuilder: (_, __, ___) => placeholder);
  }
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$error', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                  onPressed: onRetry, child: const Text('Try again')),
            ],
          ),
        ),
      );
}

/// Loads once, shows loading / error / empty / data.
/// Loads again when [source] changes.
class AsyncView<T> extends StatefulWidget {
  const AsyncView({
    super.key,
    required this.source,
    required this.load,
    required this.isEmpty,
    required this.builder,
  });
  final Object source;
  final Future<T> Function() load;
  final bool Function(T) isEmpty;
  final Widget Function(BuildContext, T) builder;

  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<T> _future = widget.load();

  @override
  void didUpdateWidget(AsyncView<T> old) {
    super.didUpdateWidget(old);
    if (old.source != widget.source) _future = widget.load();
  }

  void _retry() {
    final next = widget.load();
    setState(() {
      _future = next;
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            );
          }
          if (snap.hasError) {
            return ErrorRetry(error: snap.error!, onRetry: _retry);
          }
          final value = snap.data as T;
          if (widget.isEmpty(value)) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Nothing here yet'),
              ),
            );
          }
          return widget.builder(context, value);
        },
      );
}

/// Heart button. Hidden when the wishlist feature is off.
class WishlistButton extends StatelessWidget {
  const WishlistButton(this.product, {super.key});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (!app.config!.has('wishlist')) return const SizedBox.shrink();
    final wishlist = app.wishlist!;
    return ListenableBuilder(
      listenable: wishlist,
      builder: (context, _) {
        final saved = wishlist.contains(product);
        return IconButton(
          tooltip: saved ? 'Remove from wishlist' : 'Add to wishlist',
          icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
          onPressed: () => wishlist.toggle(product),
        );
      },
    );
  }
}

class PriceRow extends StatelessWidget {
  const PriceRow(this.product, {super.key, this.large = false});
  final Product product;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final currency = AppScope.of(context).config!.currency;
    final text = Theme.of(context).textTheme;
    final price = product.price, mrp = product.mrp;
    if (price == null) return const Text('See price in store');
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(formatPrice(currency, price),
            style: (large ? text.headlineSmall : text.titleMedium)
                ?.copyWith(fontWeight: FontWeight.bold)),
        if (mrp != null && product.discount > 0) ...[
          Text(formatPrice(currency, mrp),
              style: text.bodySmall
                  ?.copyWith(decoration: TextDecoration.lineThrough)),
          Text('${product.discount}% off', style: text.labelMedium),
        ],
      ],
    );
  }
}

class ProductCard extends StatelessWidget {
  const ProductCard(this.product, {super.key});
  final Product product;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => ProductPage(product))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppImage(product.image),
                    Align(
                      alignment: Alignment.topRight,
                      child: WishlistButton(product),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    PriceRow(product),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// Main action button. Its look (filled, tonal, outlined, elevated) comes
/// from the admin page. Shape and size come from the theme.
class AppButton extends StatelessWidget {
  const AppButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final child = Text(label);
    return switch (AppScope.of(context).config!.theme.buttonStyle) {
      'tonal' => FilledButton.tonal(onPressed: onPressed, child: child),
      'outlined' => OutlinedButton(onPressed: onPressed, child: child),
      'elevated' => ElevatedButton(onPressed: onPressed, child: child),
      _ => FilledButton(onPressed: onPressed, child: child),
    };
  }
}

/// Product in "list" layout: small picture on the left, text on the right.
class ProductTile extends StatelessWidget {
  const ProductTile(this.product, {super.key});
  final Product product;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: InkWell(
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => ProductPage(product))),
          child: Row(
            children: [
              SizedBox.square(dimension: 104, child: AppImage(product.image)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.title,
                          maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 6),
                      PriceRow(product),
                    ],
                  ),
                ),
              ),
              WishlistButton(product),
            ],
          ),
        ),
      );
}

/// Products as a grid or a list, as chosen in admin. Use inside a
/// CustomScrollView.
class ProductSliver extends StatelessWidget {
  const ProductSliver(this.items, {super.key});
  final List<Product> items;

  @override
  Widget build(BuildContext context) {
    final view = AppScope.of(context).config!.catalogView;
    if (view.layout == 'list') {
      return SliverList.builder(
        itemCount: items.length,
        itemBuilder: (_, i) => ProductTile(items[i]),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.all(8),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: view.columns,
          mainAxisExtent: view.columns >= 3 ? 250 : 290,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) => ProductCard(items[i]),
      ),
    );
  }
}
