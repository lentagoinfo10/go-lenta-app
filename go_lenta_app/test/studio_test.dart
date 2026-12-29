import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_lenta/app_state.dart';
import 'package:go_lenta/data/storefront.dart';
import 'package:go_lenta/main.dart';
import 'package:go_lenta/widgets/order_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> config() {
  final data =
      jsonDecode(File('../admin/seed.json').readAsStringSync())
          as Map<String, dynamic>;
  data['studio'] = {
    'app': {
      'brand': 'Test Shop',
      'accent': '#7654ee',
      'nav': '0321',
      'home': false,
      'designer': false,
      'crm': true,
      'shipping': 200,
    },
    'rules': [
      {'min': 10, 'price': 0, 'percent': 15, 'item': '', 'code': 'SALE'},
    ],
    'categories': [
      {'name': 'Таңдаулы', 'ru': 'Выбор', 'products': 's-lenta'},
    ],
    'items': [
      {
        'item': 's-lenta',
        'stock': 5,
        'colors': 'Ақ, Көк',
        'sizes': '',
        'photos': [],
        'video': '',
        'badge': '',
        'related': '',
      },
    ],
  };
  return data;
}

void main() {
  test('Store settings, menu order and quantity discount', () {
    final r = Storefront.fromJson(config(), kk: true).studio;
    expect(r.nav, [0, 3, 2]);
    expect(r.unit('s-lenta', 10, 990, 'sale'), 842);
    expect(r.unit('s-lenta', 9, 990, 'sale'), 990);
    expect(r.unit('s-lenta', 10, 990, ''), 990);
  });
  testWidgets('Hidden initial section falls back to a working catalog', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final data = config();
    data['studio']['app']['home'] = true;
    AppState.instance.publishStore(data);
    await t.pumpWidget(
      AppStateScope(
        notifier: AppState.instance,
        child: const MaterialApp(home: RootShell(initialIndex: 1)),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Test Shop'), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-1')), findsNothing);
    expect(find.byKey(const ValueKey('create')), findsNothing);
    data['studio']['app']['designer'] = true;
    AppState.instance.publishStore(data);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('nav-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('create')), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Studio catalog and consent form work on compact devices', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 800);
    addTearDown(t.view.reset);
    final data = config();
    AppState.instance.publishStore(data);
    await t.pumpWidget(const GoLentaApp());
    await t.pumpAndSettle();
    expect(find.text('Test Shop'), findsOneWidget);
    final c = t.element(find.text('Test Shop'));
    showOrderSheet(
      c,
      orderTitle: 'Лента',
      itemId: 's-lenta',
      price: 990,
      initialQty: 10,
      productOrder: true,
    );
    await t.pumpAndSettle();
    expect(find.text('Қоймада жеткіліксіз'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
