import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/app_controller.dart';
import '../../data/models.dart';
import '../../shared/app_actions.dart';
import '../../shared/widgets.dart';

class ProductPage extends StatelessWidget {
  const ProductPage(this.product, {super.key});
  final Product product;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: product.url));
    if (context.mounted) showMessage(context, 'Link copied');
  }

  @override
  Widget build(BuildContext context) {
    final disclosure = AppScope.of(context).config!.disclosure;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(product.store.isEmpty ? 'Deal' : product.store),
        actions: [
          WishlistButton(product),
          IconButton(
            tooltip: 'Copy link',
            icon: const Icon(Icons.copy),
            onPressed: () => _copy(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(
            height: 280,
            child: AppImage(product.image, fit: BoxFit.contain),
          ),
          const SizedBox(height: 16),
          Text(product.title, style: text.titleLarge),
          const SizedBox(height: 12),
          PriceRow(product, large: true),
          const SizedBox(height: 16),
          if (disclosure.isNotEmpty) Text(disclosure, style: text.bodySmall),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: AppButton('Get this deal',
            onPressed: () => openLink(context, product.url)),
      ),
    );
  }
}
