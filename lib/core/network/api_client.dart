import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../env.dart';
import '../json.dart';

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ApiClient {
  ApiClient(this.baseUrl, this.client, [this.map = const ApiMap({})]);
  final String baseUrl;
  final String client;
  final ApiMap map;

  bool get isDemo => baseUrl.isEmpty && Env.allowDemo;

  /// GET a list of rows. [model] is products / categories / coupons; the
  /// address and list location come from the admin's API mapping.
  Future<List<Map<String, dynamic>>> getList(
    String model, [
    Map<String, String> query = const {},
  ]) async {
    final String raw;
    if (isDemo) {
      raw = await rootBundle.loadString('assets/mock/$model.json');
    } else {
      if (baseUrl.isEmpty) throw const ApiException('API address is not set');
      raw = await _get(map.endpoint(model), query);
    }

    final Object? body;
    try {
      body = jsonDecode(raw);
    } on FormatException {
      throw const ApiException('The server sent an invalid response');
    }
    final list = findList(body, isDemo ? '' : map.listPath(model));
    if (list == null) {
      throw const ApiException('The server sent an unexpected response');
    }
    return list.map(asMap).toList();
  }

  Future<String> _get(String path, Map<String, String> query) async {
    final base = Uri.parse(baseUrl);
    final uri = base.replace(
      path: '${base.path.replaceFirst(RegExp(r'/+$'), '')}/$path',
      queryParameters: {...base.queryParameters, 'client': client, ...query},
    );
    final http.Response res;
    try {
      res = await http.get(uri, headers: {
        'Accept': 'application/json'
      }).timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const ApiException('No connection. Check your internet.');
    }
    if (res.statusCode != 200) {
      throw ApiException('Server error (${res.statusCode})');
    }
    return utf8.decode(res.bodyBytes);
  }
}
