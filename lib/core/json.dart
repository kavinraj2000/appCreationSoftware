/// Safe JSON readers. PHP often sends "1" for true, "12" for 12,
/// and [] for an empty object, so never cast API values directly.
Map<String, dynamic> asMap(Object? v) =>
    v is Map ? v.map((k, value) => MapEntry('$k', value)) : <String, dynamic>{};

List<Object?> asList(Object? v) => v is List ? v : const [];

String asString(Object? v, [String fallback = '']) {
  final s = v?.toString().trim() ?? '';
  return s.isEmpty ? fallback : s;
}

num? asNum(Object? v) =>
    v is num ? v : num.tryParse('${v ?? ''}'.replaceAll(',', '').trim());

bool asBool(Object? v, [bool fallback = false]) =>
    v == null ? fallback : v == true || v == 1 || v == '1' || v == 'true';

/// Reads a value by path: "price", "pricing.sale", "images.0".
/// If the result is a list (e.g. several images) the first item is used.
Object? dig(Object? from, String path) {
  Object? cur = from;
  for (final part in path.split('.')) {
    if (part.isEmpty) continue;
    if (cur is Map) {
      cur = cur[part];
    } else if (cur is List) {
      final i = int.tryParse(part);
      cur = (i != null && i >= 0 && i < cur.length) ? cur[i] : null;
    } else {
      return null;
    }
  }
  if (cur is List && cur.isNotEmpty && cur.first is! Map) return cur.first;
  return cur;
}

/// Finds the list of rows in an API answer.
/// With a [path] it reads exactly there. Without one it accepts [...] or the
/// first list inside the answer, e.g. {"data": {"items": [...]}}.
List<Object?>? findList(Object? body, [String path = '']) {
  if (path.isNotEmpty) {
    final v = dig(body, path);
    return v is List ? v : null;
  }
  List<Object?>? search(Object? v, int depth) {
    if (v is List) return v;
    if (v is Map && depth > 0) {
      for (final key in const ['data', 'items', 'results', 'products']) {
        final found = search(v[key], depth - 1);
        if (found != null) return found;
      }
      for (final value in v.values) {
        if (value is List) return value;
      }
      for (final value in v.values) {
        final found = value is Map ? search(value, depth - 1) : null;
        if (found != null) return found;
      }
    }
    return null;
  }

  return search(body, 3);
}
