import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_lenta/data/catalog.dart';
import 'package:go_lenta/data/storefront.dart';

Map<String, dynamic> seed() =>
    jsonDecode(File('../admin/seed.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('Studio shipping replaces free delivery only in default promos', () {
    final data = seed();
    data['studio'] = {
      'app': {'shipping': 1500},
    };
    for (final kk in [true, false]) {
      final store = Storefront.fromJson(data, kk: kk);
      expect(store.deliveryInfo, tenge(1500));
      expect(
        store.home.firstWhere((p) => p.id == 'home-3').subtitle,
        tenge(1500),
      );
      expect(
        store.banners.firstWhere((p) => p.id == 'promo-3').title,
        contains(tenge(1500)),
      );
    }
    data['promos'].last['titleKk'] = 'Жаңа акция';
    expect(
      Storefront.fromJson(data, kk: true).banners.last.title,
      'Жаңа акция',
    );
  });

  test('Public config preserves bundled products and localized promotions', () {
    final data = seed();
    final ru = Storefront.fromJson(data, kk: false);
    final kk = Storefront.fromJson(data, kk: true);
    expect(ru.products.map((p) => p.id), products.map((p) => p.id));
    expect(ru.accessories.map((p) => p.group), accessories.map((p) => p.group));
    expect(ru.phone, phoneDisplay);
    expect(kk.home[1].title, '51%-ға дейін жеңілдік');
    expect(kk.banners.length, 3);
    expect(kk.products.first.title, isNot(ru.products.first.title));
  });

  test('Empty shelves and custom accessory IDs follow admin visibility', () {
    final data = seed();
    final rows = data['products'] as List;
    data['products'] = [
      {...rows.first as Map, 'visible': false},
      {
        ...rows.last as Map,
        'id': 'a-generated',
        'category': 5,
        'image': '/uploads/1234567890.png',
        'price': 1234,
      },
    ];
    data['promos'] = [];
    final store = Storefront.fromJson(data, kk: true);
    expect(store.products, isEmpty);
    expect(store.accessories.single.group, 5);
    expect(store.accessories.single.price, 1234);
    expect(store.home.length, 1);
    expect(store.banners, isEmpty);
  });

  test('Invalid updates cannot replace the last good catalog', () {
    final data = seed();
    data['products'][0]['image'] = 'https://other.example/image.png';
    expect(() => Storefront.fromJson(data, kk: true), throwsFormatException);
  });
}
