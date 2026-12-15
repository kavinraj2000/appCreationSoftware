import 'package:flutter/material.dart';

import '../../core/config/app_controller.dart';
import '../../shared/widgets.dart';

class WishlistPage extends StatelessWidget {
  const WishlistPage({super.key});

  @override
  Widget build(BuildContext context) {
    final wishlist = AppScope.of(context).wishlist!;
    return ListenableBuilder(
      listenable: wishlist,
      builder: (context, _) {
        final items = wishlist.items;
        if (items.isEmpty) {
          return const Center(
              child: Text('Tap the heart on a deal to save it'));
        }
        return CustomScrollView(slivers: [ProductSliver(items)]);
      },
    );
  }
}
