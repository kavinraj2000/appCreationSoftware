import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../data/catalog_repository.dart';
import '../../data/wishlist_store.dart';
import '../env.dart';
import '../network/api_client.dart';
import 'app_config.dart';
import 'config_service.dart';

/// Holds the current brand. The whole app rebuilds when it changes.
class AppController extends ChangeNotifier {
  AppController({ConfigService? service})
      : _service = service ?? ConfigService();

  final ConfigService _service;
  String _client = Env.clientId;
  int _run = 0;
  DateTime? _lastFetch;

  AppConfig? config;
  CatalogRepository? catalog;
  WishlistStore? wishlist;
  Object? error;

  bool get needsUpdate => Env.buildNumber < (config?.minBuild ?? 0);

  Future<void> start([String? client]) async {
    final run = ++_run; // ignore results from an older start()
    if (client != null) _client = client;
    error = null;
    final local = await _service.loadLocal(_client);
    if (run != _run) return;
    if (local != null) _apply(local);
    await _refresh(run);
  }

  /// Called when the app returns to the foreground.
  Future<void> refreshIfOld() async {
    final last = _lastFetch;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(minutes: 10)) {
      return;
    }
    await _refresh(_run);
  }

  Future<void> _refresh(int run) async {
    try {
      _lastFetch = DateTime.now();
      final remote = await _service.fetchRemote(_client);
      if (run != _run) return;
      if (remote != null) {
        _apply(remote);
      } else if (config == null) {
        throw Exception('No config found for "$_client"');
      }
    } catch (e) {
      if (run != _run) return;
      debugPrint('Config refresh failed: $e');
      _lastFetch = null; // try again on next resume
      if (config == null) {
        error = e;
        notifyListeners();
      }
    }
  }

  void _apply(AppConfig next) {
    final old = config;
    if (catalog == null ||
        old?.client != next.client ||
        old?.apiBase != next.apiBase ||
        '${old?.apiMap}' != '${next.apiMap}') {
      catalog =
          CatalogRepository(ApiClient(next.apiBase, next.client, next.apiMap));
    }
    if (wishlist == null || old?.client != next.client) {
      wishlist = WishlistStore(next.client)..load();
    }
    config = next;
    error = null;
    notifyListeners();
  }
}

/// Gives every screen access to the brand: AppScope.of(context).config!
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
