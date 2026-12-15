import 'package:flutter/foundation.dart';

/// Values fixed when the APK is built, passed with --dart-define.
class Env {
  static const clientId =
      String.fromEnvironment('CLIENT_ID', defaultValue: 'roobai');

  /// Central config endpoint, e.g. https://admin.example.com/api/app-config
  static const configUrl = String.fromEnvironment('CONFIG_URL');

  /// Must match --build-number.
  static const buildNumber =
      int.fromEnvironment('BUILD_NUMBER', defaultValue: 1);

  /// Sample data is only allowed in debug builds, or when DEMO=true is passed,
  /// so a real release can never show sample products by mistake.
  static const allowDemo = kDebugMode || bool.fromEnvironment('DEMO');

  /// Brands you can switch between in demo mode (assets/config/<id>.json).
  static const demoClients = ['roobai', 'roobae', 'deonus'];
}
