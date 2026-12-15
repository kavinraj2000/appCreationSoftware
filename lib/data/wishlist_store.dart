import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/json.dart';
import 'models.dart';

/// Wishlist saved on the phone, separate for each brand.
class WishlistStore extends ChangeNotifier {
  WishlistStore(String client) : _key = 'wishlist_$client';
  final String _key;
  final Map<String, Product> _items = {};

  List<Product> get items => _items.values.toList().reversed.toList();
  bool contains(Product p) => _items.containsKey(p.id);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = asList(jsonDecode(prefs.getString(_key) ?? '[]'));
      for (final row in saved) {
        final p = Product.fromJson(asMap(row));
        _items.putIfAbsent(p.id, () => p);
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Wishlist not loaded: $e');
    }
  }

  Future<void> toggle(Product p) async {
    if (_items.remove(p.id) == null) _items[p.id] = p;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode([for (final i in _items.values) i.toJson()]));
  }
}
