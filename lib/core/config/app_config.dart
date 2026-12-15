import '../json.dart';

/// One block on the home page, e.g. type "banner" with its data.
class SectionConfig {
  const SectionConfig(this.type, this.data);
  final String type;
  final Map<String, dynamic> data;
}

/// Tells the app what the product API looks like, so any API works.
/// The admin page fills it in with "Detect from API".
/// {"products": {"path":"items", "list":"data.rows",
///   "fields": {"title":"name", "price":"pricing.sale"}},
///  "params": {"page":"pg"}}
class ApiMap {
  const ApiMap(this._j);
  final Map<String, dynamic> _j;

  Map<String, dynamic> _of(String model) => asMap(_j[model]);

  /// URL path for "products" / "categories" / "coupons".
  String endpoint(String model) => asString(_of(model)['path'], model);

  /// Where the rows are inside the answer. Empty = detect.
  String listPath(String model) => asString(_of(model)['list']);

  /// Our field name -> field name in the API.
  Map<String, String> fields(String model) => {
        for (final e in asMap(_of(model)['fields']).entries)
          if (asString(e.value).isNotEmpty) e.key: asString(e.value),
      };

  /// Query names: page, limit, category, q.
  String param(String name) => asString(asMap(_j['params'])[name], name);

  @override
  String toString() => '$_j';
}

class ThemeConfig {
  ThemeConfig.fromJson(Map<String, dynamic> j)
      : mode = asString(j['mode'], 'system'),
        primary = asString(j['primary']),
        secondary = asString(j['secondary']),
        radius = (asNum(j['radius']) ?? 12).toDouble().clamp(0, 40).toDouble(),
        font = asString(j['font'], 'default'),
        fontScale =
            (asNum(j['font_scale']) ?? 1).toDouble().clamp(0.8, 1.4).toDouble(),
        buttonStyle = asString(j['button_style'], 'filled'),
        buttonShape = asString(j['button_shape'], 'rounded'),
        buttonSize = asString(j['button_size'], 'medium');

  final String mode; // light | dark | system
  final String primary;
  final String secondary;
  final double radius;

  /// default | serif | mono | condensed | casual
  final String font;
  final double fontScale;

  /// filled | tonal | outlined | elevated
  final String buttonStyle;

  /// rounded (uses radius) | pill | square
  final String buttonShape;

  /// small | medium | large
  final String buttonSize;
}

/// How product lists look and page. Set in the admin "Product list" box.
class CatalogConfig {
  CatalogConfig.fromJson(Map<String, dynamic> j)
      : layout = asString(j['layout'], 'grid'),
        columns = (asNum(j['columns']) ?? 2).toInt().clamp(1, 4).toInt(),
        pagination = asString(j['pagination'], 'scroll'),
        pageSize = (asNum(j['page_size']) ?? 20).toInt().clamp(4, 50).toInt();

  final String layout; // grid | list
  final int columns; // grid only
  final String pagination; // scroll | button | pages
  final int pageSize;
}

class AppConfig {
  AppConfig._({
    required this.client,
    required this.appName,
    required this.logoUrl,
    required this.apiBase,
    required this.currency,
    required this.minBuild,
    required this.updateUrl,
    required this.disclosure,
    required this.theme,
    required this.catalogView,
    required this.apiMap,
    required this.features,
    required this.nav,
    required this.home,
  });

  factory AppConfig.fromJson(Map<String, dynamic> j) {
    final client = asString(j['client']);
    final appName = asString(j['app_name']);
    if (client.isEmpty || appName.isEmpty) {
      throw const FormatException('Config needs "client" and "app_name"');
    }
    return AppConfig._(
      client: client,
      appName: appName,
      logoUrl: asString(j['logo_url']),
      apiBase: asString(j['api_base']),
      currency: asString(j['currency'], '₹'),
      minBuild: (asNum(j['min_build']) ?? 1).toInt(),
      updateUrl: asString(j['update_url']),
      disclosure: asString(j['disclosure']),
      theme: ThemeConfig.fromJson(asMap(j['theme'])),
      catalogView: CatalogConfig.fromJson(asMap(j['catalog'])),
      apiMap: ApiMap(asMap(j['api_map'])),
      features: {
        for (final e in asMap(j['features']).entries)
          if (asBool(e.value)) e.key,
      },
      nav: [for (final v in asList(j['nav'])) asString(v)],
      home: [
        for (final s in asList(j['home']).map(asMap))
          SectionConfig(asString(s['type']), asMap(s['data'])),
      ],
    );
  }

  final String client, appName, logoUrl, apiBase, currency;
  final String updateUrl, disclosure;
  final int minBuild;
  final ThemeConfig theme;
  final CatalogConfig catalogView;
  final ApiMap apiMap;
  final Set<String> features;
  final List<String> nav;
  final List<SectionConfig> home;

  /// Home is always on. Everything else is controlled by the admin page.
  bool has(String feature) => feature == 'home' || features.contains(feature);
}
