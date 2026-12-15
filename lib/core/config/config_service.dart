import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../env.dart';
import '../json.dart';
import 'app_config.dart';

/// Order: last saved config, then the file inside the APK, then the API.
class ConfigService {
  String _key(String client) => 'app_config_$client';

  /// Accepts either the config itself or {"data": {...config...}}.
  AppConfig _parse(String raw, String client) {
    final body = asMap(jsonDecode(raw));
    final config =
        AppConfig.fromJson(body['data'] is Map ? asMap(body['data']) : body);
    if (config.client != client) {
      throw FormatException('Config is for "${config.client}", not "$client"');
    }
    return config;
  }

  Future<AppConfig?> loadLocal(String client) async {
    // Without a config API, always read the file so edits show up at once.
    if (Env.configUrl.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getString(_key(client));
        if (saved != null) return _parse(saved, client);
      } catch (e) {
        debugPrint('Saved config ignored: $e');
      }
    }
    try {
      return _parse(
          await rootBundle.loadString('assets/config/$client.json'), client);
    } catch (e) {
      debugPrint('No bundled config for $client: $e');
      return null;
    }
  }

  /// Returns null when no CONFIG_URL was given. Throws if the request fails.
  Future<AppConfig?> fetchRemote(String client) async {
    if (Env.configUrl.isEmpty) return null;
    final base = Uri.parse(Env.configUrl);
    final uri = base.replace(queryParameters: {
      ...base.queryParameters,
      'client': client,
      'build': '${Env.buildNumber}',
    });
    final res = await http.get(uri, headers: {
      'Accept': 'application/json'
    }).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      throw Exception('Config API returned ${res.statusCode}');
    }
    final raw = utf8.decode(res.bodyBytes);
    final config = _parse(raw, client); // save only if it is valid
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(client), raw);
    return config;
  }
}
