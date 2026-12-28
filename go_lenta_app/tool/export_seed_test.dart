import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_lenta/app_state.dart';
import 'package:go_lenta/data/catalog.dart';
import 'package:go_lenta/data/promos.dart';
import 'package:go_lenta/l10n.dart';

String _kk(String value) => L10n.forLanguage(AppLanguage.kk, value);

Map<String, dynamic> _promo(Promo promo, String placement, int index) => {
  'id': '$placement-${index + 1}',
  'placement': placement,
  'title': promo.title,
  'titleKk': _kk(promo.title),
  'subtitle': promo.subtitle,
  'subtitleKk': _kk(promo.subtitle),
  'badge': promo.badge,
  'badgeKk': _kk(promo.badge),
  'image': promo.image ?? '',
  'visible': true,
};

// Explicit maintainer command. Not run by the regular test suite.
// From go_lenta_app: flutter test --no-pub tool/export_seed_test.dart
void main() {
  test(
    'Export bundled products, accessories and banners for GO LENTA',
    () async {
      final seed = {
        'revision': 1,
        'products': [
          for (final p in products)
            {
              'id': p.id,
              'category': categories.indexOf(p.category),
              'title': p.title,
              'titleKk': _kk(p.title),
              'price': p.price,
              'oldPrice': p.oldPrice,
              'image': p.image,
              'visible': true,
              'includes': p.includes,
              'includesKk': p.includes.map(_kk).toList(),
              'gifts': p.gifts,
              'giftsKk': p.gifts.map(_kk).toList(),
              'note': p.note ?? '',
              'noteKk': _kk(p.note ?? ''),
            },
          for (final a in accessories)
            {
              'id': a.id,
              'category': a.group,
              'title': a.title,
              'titleKk': _kk(a.title),
              'price': a.price,
              'oldPrice': a.oldPrice,
              'image': a.image,
              'visible': true,
              'includes': <String>[],
              'includesKk': <String>[],
              'gifts': <String>[],
              'giftsKk': <String>[],
              'note': '',
              'noteKk': '',
            },
        ],
        'promos': [
          for (final (index, promo) in homePromos.skip(1).indexed)
            _promo(promo, 'home', index),
          for (final (index, promo) in promoBanners.indexed)
            _promo(promo, 'promo', index),
        ],
        'settings': {
          'whatsapp': whatsAppNumber,
          'address': address,
          'addressKk': _kk(address),
          'hours': workingHours,
          'hoursKk': _kk(workingHours),
          'flatPrice': 990,
          'scarfPrice': 990,
        },
      };
      final file = File('../admin/seed.json');
      await file.parent.create(recursive: true);
      await file.writeAsString(
        '${const JsonEncoder.withIndent('  ').convert(seed)}\n',
      );
    },
  );
}
