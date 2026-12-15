import 'package:flutter/material.dart';

import '../core/config/app_config.dart';
import 'catalog/catalog_pages.dart';
import 'coupons/coupons_page.dart';
import 'home/home_page.dart';
import 'wishlist/wishlist_page.dart';

class AppFeature {
  const AppFeature(this.key, this.title, this.icon, this.page);

  /// Same key as in the admin page / config JSON.
  final String key;
  final String title;
  final IconData icon;

  /// Page body only. The app bar is added around it.
  final WidgetBuilder page;
}

/// To add a feature: create its folder, then add one line here.
final List<AppFeature> allFeatures = [
  AppFeature('home', 'Home', Icons.home_outlined, (_) => const HomePage()),
  AppFeature(
      'deals', 'Deals', Icons.local_offer_outlined, (_) => const DealsPage()),
  AppFeature('categories', 'Categories', Icons.grid_view_outlined,
      (_) => const CategoriesPage()),
  AppFeature('coupons', 'Coupons', Icons.confirmation_number_outlined,
      (_) => const CouponsPage()),
  AppFeature('wishlist', 'Wishlist', Icons.favorite_border,
      (_) => const WishlistPage()),
  AppFeature('search', 'Search', Icons.search, (_) => const SearchPage()),
];

/// Returns the feature only if this app version has it AND admin enabled it.
AppFeature? enabledFeature(AppConfig config, String key) {
  if (!config.has(key)) return null;
  for (final f in allFeatures) {
    if (f.key == key) return f;
  }
  return null;
}

/// Tabs in the order chosen in admin. Home is always present.
List<AppFeature> navFeatures(AppConfig config) {
  final keys = {if (!config.nav.contains('home')) 'home', ...config.nav};
  return [
    for (final k in keys)
      if (enabledFeature(config, k) case final AppFeature f) f,
  ];
}

/// Opens a feature as a full screen with its own app bar.
void openFeature(BuildContext context, AppFeature feature) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (context) => Scaffold(
      appBar: AppBar(title: Text(feature.title)),
      body: feature.page(context),
    ),
  ));
}
