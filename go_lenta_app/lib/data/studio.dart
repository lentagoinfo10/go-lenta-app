import 'package:flutter/material.dart';

class Studio {
  final Map data;
  final bool kk;
  const Studio([this.data = const {}, this.kk = true]);
  Map get app => data['app'] as Map? ?? const {};
  List<Map> rows(String key) => (data[key] as List? ?? const []).cast<Map>();
  String text(Map r, String key) =>
      (kk ? r[key] : r['${key}Ru']) as String? ?? '';
  String localized(Map r) => (kk ? r['kk'] : r['ru']) as String? ?? '';
  String get brand =>
      app['brand']?.toString().isNotEmpty == true ? app['brand'] : 'GO LENTA';
  Color? get accent => color(app['accent']);
  static Color? color(dynamic value) {
    if (value is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
      return null;
    }
    return Color(int.parse('ff${value.substring(1)}', radix: 16));
  }

  bool enabled(String key) => app[key] != false;
  List<int> get nav {
    final ids = (app['nav'] as String? ?? '0123')
        .split('')
        .map(int.tryParse)
        .whereType<int>()
        .where((n) => n >= 0 && n < 4)
        .toSet();
    return [
      0,
      for (final i in ids)
        if (i != 0 && enabled(['', 'designer', 'accessories', 'contacts'][i]))
          i,
    ];
  }

  Map options(String item) =>
      rows('items').where((o) => o['item'] == item).firstOrNull ?? const {};
  static bool active(Map r) {
    final now = DateTime.now();
    final start = DateTime.tryParse(r['from'] ?? '');
    final end = DateTime.tryParse(r['until'] ?? '');
    return (start == null || !now.isBefore(start)) &&
        (end == null || now.isBefore(end));
  }

  int unit(String item, int qty, int base, String code) {
    var best = base;
    for (final rule in rows('rules')) {
      if (!active(rule) ||
          rule['item'] != '' && rule['item'] != item ||
          qty < rule['min'] ||
          rule['code'] != '' &&
              rule['code'].toString().toUpperCase() !=
                  code.trim().toUpperCase()) {
        continue;
      }
      final int price = rule['price'] > 0
          ? rule['price']
          : (base * (100 - rule['percent']) / 100).round();
      if (price < best) best = price < 1 ? 1 : price;
    }
    return best;
  }
}
