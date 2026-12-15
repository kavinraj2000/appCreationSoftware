import 'dart:convert';
import 'dart:io';

import 'package:android_apps/core/config/app_config.dart';
import 'package:android_apps/core/json.dart';
import 'package:android_apps/core/theme/app_theme.dart';
import 'package:android_apps/data/models.dart';
import 'package:android_apps/features/feature_registry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  apiMappingTest();
  adminOptionsTest();
  test('every bundled brand file is valid', () {
    for (final id in ['roobai', 'roobae', 'deonus']) {
      final raw = File('assets/config/$id.json').readAsStringSync();
      final config = AppConfig.fromJson(asMap(jsonDecode(raw)));
      expect(config.client, id);
      expect(navFeatures(config).first.key, 'home');
    }
  });

  test('handles PHP style values', () {
    final config = AppConfig.fromJson({
      'client': 'x',
      'app_name': 'X',
      'min_build': '3',
      'theme': <Object?>[],
      'features': {'deals': '1', 'coupons': 0},
    });
    expect(config.minBuild, 3);
    expect(config.has('deals'), isTrue);
    expect(config.has('coupons'), isFalse);
  });

  test('a feature that is off or unknown is not in the tabs', () {
    final config = AppConfig.fromJson({
      'client': 'x',
      'app_name': 'X',
      'features': {'deals': true, 'future_feature': true},
      'nav': ['deals', 'coupons', 'future_feature'],
    });
    expect(navFeatures(config).map((f) => f.key), ['home', 'deals']);
  });

  test('colors and prices', () {
    expect(hexColor('#E53935', Colors.blue), const Color(0xFFE53935));
    expect(hexColor('bad', Colors.blue), Colors.blue);
    expect(formatPrice('₹', 599), '₹599');
    expect(formatPrice('₹', 21990), '₹21,990');
    expect(formatPrice('₹', 12345678), '₹1,23,45,678');
    expect(formatPrice('₹', 1299.5), '₹1,299.50');
  });
}

void adminOptionsTest() {
  test('admin look and list options are read, with safe defaults', () {
    final c = AppConfig.fromJson({
      'client': 'x',
      'app_name': 'X',
      'theme': {'font': 'serif', 'font_scale': 9, 'button_shape': 'pill'},
      'catalog': {'layout': 'list', 'pagination': 'pages', 'page_size': 1},
      'home': [
        {
          'type': 'carousel',
          'data': {'slides': []}
        }
      ],
    });
    expect(c.theme.font, 'serif');
    expect(c.theme.fontScale, 1.4); // limited
    expect(c.theme.buttonStyle, 'filled'); // default
    expect(fontFamilyOf(c.theme), 'serif');
    expect(c.catalogView.layout, 'list');
    expect(c.catalogView.pageSize, 4); // limited
    expect(
        AppConfig.fromJson({'client': 'y', 'app_name': 'Y'})
            .catalogView
            .pagination,
        'scroll');
  });
}

void apiMappingTest() {
  test('any API shape is read through the admin field mapping', () {
    final body = jsonDecode(
        '{"status":"ok","result":{"rows":[{"product_id":77,"productName":"Phone X",'
        '"pricing":{"sale":"12,999","original":15999},"images":["http://i/1.png","http://i/2.png"],'
        '"seller":"Shop A","deeplink":"https://e.com/1","cat":"mobiles"}]}}');
    // Detected automatically, or set with the "Where the list is" box.
    expect(findList(body)!.length, 1);
    expect(findList(body, 'result.rows')!.length, 1);
    expect(findList(body, 'nothing.here'), isNull);

    final map = ApiMap({
      'products': {
        'fields': {
          'id': 'product_id',
          'title': 'productName',
          'price': 'pricing.sale',
          'mrp': 'pricing.original',
          'image': 'images',
          'store': 'seller',
          'url': 'deeplink',
          'category': 'cat',
        }
      },
    });
    final p =
        Product.fromJson(asMap(findList(body)!.first), map.fields('products'));
    expect(p.id, '77');
    expect(p.title, 'Phone X');
    expect(p.price, 12999);
    expect(p.discount, 18);
    expect(p.image, 'http://i/1.png'); // first of the list
    expect(p.store, 'Shop A');
    expect(p.category, 'mobiles');
    expect(map.endpoint('coupons'), 'coupons'); // default
    expect(map.param('page'), 'page');
  });

  test('without a mapping the standard field names still work', () {
    final p = Product.fromJson({'id': 1, 'title': 'A', 'price': 5});
    expect(p.title, 'A');
    expect(p.price, 5);
  });
}
