import '../core/json.dart';

/// If your API uses other field names, change only this file.
///
/// [f] maps our field names to the API's, e.g. {"title": "name"}. It comes
/// from the admin page ("Detect from API"), so no code change is needed.
class Product {
  Product.fromJson(Map<String, dynamic> j, [Map<String, String> f = const {}])
      : id = asString(dig(j, f['id'] ?? 'id')),
        title = asString(dig(j, f['title'] ?? 'title'), 'Untitled'),
        image = asString(dig(j, f['image'] ?? 'image')),
        price = asNum(dig(j, f['price'] ?? 'price')),
        mrp = asNum(dig(j, f['mrp'] ?? 'mrp')),
        store = asString(dig(j, f['store'] ?? 'store')),
        category = asString(dig(j, f['category'] ?? 'category')),
        url = asString(dig(j, f['url'] ?? 'url'));

  final String id, title, image, store, category, url;
  final num? price, mrp;

  int get discount {
    final p = price, m = mrp;
    if (p == null || m == null || m <= 0 || p >= m) return 0;
    return ((m - p) * 100 / m).floor();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'image': image,
        'price': price,
        'mrp': mrp,
        'store': store,
        'category': category,
        'url': url,
      };
}

class Category {
  Category.fromJson(Map<String, dynamic> j, [Map<String, String> f = const {}])
      : id = asString(dig(j, f['id'] ?? 'id')),
        name = asString(dig(j, f['name'] ?? 'name')),
        image = asString(dig(j, f['image'] ?? 'image'));
  final String id, name, image;
}

class Coupon {
  Coupon.fromJson(Map<String, dynamic> j, [Map<String, String> f = const {}])
      : title = asString(dig(j, f['title'] ?? 'title')),
        code = asString(dig(j, f['code'] ?? 'code')),
        store = asString(dig(j, f['store'] ?? 'store')),
        url = asString(dig(j, f['url'] ?? 'url'));
  final String title, code, store, url;
}

/// 129999 -> "₹1,29,999"
String formatPrice(String currency, num value) {
  final whole = value == value.roundToDouble();
  final parts = value.abs().toStringAsFixed(whole ? 0 : 2).split('.');
  var head = parts[0];
  var out = head;
  if (head.length > 3) {
    out = head.substring(head.length - 3);
    head = head.substring(0, head.length - 3);
    while (head.length > 2) {
      out = '${head.substring(head.length - 2)},$out';
      head = head.substring(0, head.length - 2);
    }
    out = '$head,$out';
  }
  final decimals = parts.length > 1 ? '.${parts[1]}' : '';
  return '${value < 0 ? '-' : ''}$currency$out$decimals';
}
