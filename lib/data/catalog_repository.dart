import '../core/network/api_client.dart';
import 'models.dart';

/// All product API calls. If your endpoints differ, change only this file.
class CatalogRepository {
  CatalogRepository(this._api);
  final ApiClient _api;

  static const pageSize = 20;

  Future<List<Product>> products({
    String category = '',
    String query = '',
    int page = 1,
    int limit = pageSize,
  }) async {
    final m = _api.map;
    final rows = await _api.getList('products', {
      m.param('page'): '$page',
      m.param('limit'): '$limit',
      if (category.isNotEmpty) m.param('category'): category,
      if (query.isNotEmpty) m.param('q'): query,
    });
    final fields = m.fields('products');
    var items = rows.map((r) => Product.fromJson(r, fields));
    if (_api.isDemo) {
      // The sample file has one page, so filter it here like a server would.
      final q = query.toLowerCase();
      items = items
          .where((p) => category.isEmpty || p.category == category)
          .where((p) => p.title.toLowerCase().contains(q))
          .skip((page - 1) * limit)
          .take(limit);
    }
    return items.toList();
  }

  Future<List<Category>> categories() async =>
      (await _api.getList('categories'))
          .map((r) => Category.fromJson(r, _api.map.fields('categories')))
          .toList();

  Future<List<Coupon>> coupons() async => (await _api.getList('coupons'))
      .map((r) => Coupon.fromJson(r, _api.map.fields('coupons')))
      .toList();
}
