import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config/app_controller.dart';
import '../core/json.dart';
import '../features/catalog/catalog_pages.dart';
import '../features/feature_registry.dart';

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Opens web links only, in the browser or the store's own app.
Future<void> openLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  var opened = false;
  if (uri != null && (uri.isScheme('https') || uri.isScheme('http'))) {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
  }
  if (!opened && context.mounted) {
    showMessage(context, 'Could not open this link');
  }
}

/// Tap actions set in admin:
/// {"type":"feature","value":"coupons"}
/// {"type":"category","value":"electronics","title":"Electronics"}
/// {"type":"url","value":"https://..."}
void runAction(BuildContext context, Map<String, dynamic> action) {
  final value = asString(action['value']);
  switch (asString(action['type'])) {
    case 'feature':
      final feature = enabledFeature(AppScope.of(context).config!, value);
      if (feature != null) openFeature(context, feature);
    case 'category':
      openCategory(context, value, asString(action['title'], value));
    case 'url':
      openLink(context, value);
  }
}
