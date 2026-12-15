import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/app_controller.dart';
import '../../data/models.dart';
import '../../shared/app_actions.dart';
import '../../shared/widgets.dart';

class CouponsPage extends StatelessWidget {
  const CouponsPage({super.key});

  Future<void> _use(BuildContext context, Coupon c) async {
    if (c.code.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: c.code));
      if (!context.mounted) return;
      showMessage(context, 'Code ${c.code} copied');
    }
    if (c.url.isNotEmpty) await openLink(context, c.url);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = AppScope.of(context).catalog!;
    return AsyncView<List<Coupon>>(
      source: catalog,
      load: catalog.coupons,
      isEmpty: (items) => items.isEmpty,
      builder: (context, items) => ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: items.length,
        itemBuilder: (context, i) {
          final c = items[i];
          return Card(
            child: ListTile(
              title: Text(c.title),
              subtitle: Text(c.store),
              trailing: OutlinedButton(
                onPressed: () => _use(context, c),
                child: Text(c.code.isEmpty ? 'Open' : c.code),
              ),
            ),
          );
        },
      ),
    );
  }
}
