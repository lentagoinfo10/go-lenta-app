import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_lenta/app_state.dart';
import 'package:go_lenta/data/catalog.dart';
import 'package:go_lenta/main.dart';
import 'package:go_lenta/screens/accessories_screen.dart';
import 'package:go_lenta/screens/catalog_screen.dart';
import 'package:go_lenta/screens/contacts_screen.dart';
import 'package:go_lenta/screens/designer_screen.dart';
import 'package:go_lenta/screens/product_screen.dart';
import 'package:go_lenta/widgets/company_info.dart';
import 'package:go_lenta/widgets/floating_navigation.dart';
import 'package:go_lenta/widgets/order_sheet.dart';
import 'package:go_lenta/widgets/product_card.dart';
import 'package:go_lenta/widgets/promo_carousel.dart';
import 'package:go_lenta/widgets/ribbon_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  // Use the bundled glyph metrics for narrow layouts instead of the test font.
  final fonts =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in fonts) {
    final loader = FontLoader(family['family'] as String);
    for (final font in family['fonts'] as List) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _launch(
  WidgetTester tester,
  Size size, {
  Map<String, Object> prefs = const {},
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  await AppState.instance.load();
  await tester.pumpWidget(const GoLentaApp());
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Finder _navItem(int index) => find.byKey(ValueKey('nav-$index'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  for (final size in [const Size(360, 800), const Size(800, 360)]) {
    testWidgets('All four tabs fit at ${size.width} × ${size.height}', (
      tester,
    ) async {
      final landscape = size.width > size.height;
      final inset = FakeViewPadding(bottom: landscape ? 0 : 24);
      tester.view.padding = inset;
      tester.view.viewPadding = inset;
      await _launch(
        tester,
        size,
        prefs: landscape ? {'dark_mode': false, 'language': 'ru'} : {},
      );
      expect(
        Theme.of(tester.element(find.byType(CatalogScreen))).brightness,
        landscape ? Brightness.light : Brightness.dark,
      );
      expect(
        find.text(landscape ? '9–11 класс' : '9–11 сынып'),
        findsOneWidget,
      );
      final nav = find.byType(FloatingNavigation);
      expect(
        find.descendant(of: nav, matching: find.byType(Text)),
        findsNothing,
      );
      final labels = landscape
          ? const ['Каталог', 'Дизайн', 'Аксессуары', 'Контакты']
          : const ['Каталог', 'Дизайн', 'Аксессуарлар', 'Байланыс'];
      for (final (index, label) in labels.indexed) {
        final item = _navItem(index);
        final area = tester.getRect(item);
        expect(area.shortestSide, greaterThanOrEqualTo(48));
        expect(area.bottom, lessThan(size.height - inset.bottom));
        expect(
          tester.getSemantics(item),
          isSemantics(label: label, isButton: true, isSelected: index == 0),
        );
      }
      for (final (index, screen) in [
        (1, DesignerScreen),
        (2, AccessoriesScreen),
        (3, ContactsScreen),
        (0, CatalogScreen),
      ]) {
        await _tap(tester, _navItem(index));
        expect(find.byType(screen), findsOneWidget);
        if (screen == AccessoriesScreen) {
          expect(
            find.text(
              landscape
                  ? 'Можно добавить к комбо или купить отдельно.'
                  : 'Жиынтыққа қосыңыз немесе бөлек сатып алыңыз.',
            ),
            findsNothing,
          );
        }
        expect(tester.widget<FloatingNavigation>(nav).selectedIndex, index);
        expect(
          tester.getSemantics(_navItem(index)),
          isSemantics(isSelected: true),
        );
      }
    });
  }

  testWidgets('Language and theme changes persist when preferences reload', (
    tester,
  ) async {
    await _launch(tester, const Size(375, 812));
    expect(find.text('ҚАЗ'), findsOneWidget);
    await _tap(tester, find.text('ҚАЗ'));
    await _tap(tester, find.text('Русский'));
    await _tap(tester, find.byIcon(Icons.wb_sunny_outlined));
    await AppState.instance.load();
    await tester.pumpAndSettle();
    expect(find.text('РУС'), findsOneWidget);
    expect(find.text('9–11 класс'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.byType(CatalogScreen))).brightness,
      Brightness.light,
    );
    await _tap(tester, find.text('РУС'));
    await _tap(tester, find.text('Қазақша'));
    expect(find.text('9–11 сынып'), findsOneWidget);
  });

  testWidgets('Home banners and the pinned catalog swipe independently', (
    tester,
  ) async {
    await _launch(tester, const Size(400, 889));
    final banners = find.byType(PromoCarousel).first;
    await tester.drag(banners, const Offset(-330, 0));
    await tester.pumpAndSettle();
    expect(find.text('51%-ға дейін жеңілдік'), findsOneWidget);
    expect(
      tester.widget<CategoryStrip>(find.byType(CategoryStrip)).selected,
      0,
    );
    await tester.drag(find.byType(ProductCard).first, const Offset(-340, 0));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CategoryStrip>(find.byType(CategoryStrip)).selected,
      1,
    );
    await _tap(tester, find.text('Сәтен'));
    expect(
      tester.widget<CategoryStrip>(find.byType(CategoryStrip)).selected,
      2,
    );
    for (
      int i = 0;
      i < 8 && find.byType(CompanyInfo).hitTestable().evaluate().isEmpty;
      i++
    ) {
      await tester.dragFrom(const Offset(195, 690), const Offset(0, -530));
      await tester.pumpAndSettle();
    }
    expect(find.text('GO LENTA туралы'), findsOneWidget);
    expect(find.text('Сәтен').hitTestable(), findsOneWidget);
    expect(find.text('Акциялар'), findsOneWidget);
    expect(find.text('925+'), findsOneWidget);
  });

  testWidgets(
    'A 150 cm scarf has two 38 cm print areas and preserves edits across modes',
    (tester) async {
      await _launch(tester, const Size(400, 889));
      await _tap(tester, find.byKey(const ValueKey('create')));
      await _tap(tester, find.text('Шарф-лента'));
      final scarf = find.byWidgetPredicate(
        (w) => w is RibbonPreview && w.width == 1500,
      );
      expect(tester.getSize(scarf), const Size(1500, 100));
      await Scrollable.ensureVisible(
        tester.element(find.text('02')),
        alignment: .8,
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.text('02'));
      await _tap(tester, find.text('Мәтін'));
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Түлек 2027');
      await tester.enterText(fields.at(1), 'Аружан Қайратқызы');
      await tester.enterText(fields.at(2), '№75 мектеп');
      await tester.pumpAndSettle();

      Finder printArea(String side) => find.descendant(
        of: scarf,
        matching: find.byKey(ValueKey('scarf-$side-print')),
      );
      final left = printArea('left');
      final right = printArea('right');
      final canvas = tester.getRect(scarf);
      for (final area in [left, right]) {
        expect(tester.getSize(area).width, closeTo(380, .001));
        expect(canvas.contains(tester.getCenter(area)), isTrue);
      }
      expect(tester.getRect(left).right, lessThan(canvas.center.dx));
      expect(tester.getRect(right).left, greaterThan(canvas.center.dx));
      for (final (area, text) in [
        (left, 'Түлек 2027'),
        (right, 'Аружан Қайратқызы'),
        (right, '№75 мектеп'),
      ]) {
        expect(
          find.descendant(
            of: area,
            matching: find.text(text, findRichText: true),
          ),
          findsOneWidget,
        );
      }

      final design = tester.widget<RibbonPreview>(scarf).design;
      expect(design.kind, RibbonKind.scarf);
      expect(design.visible.summary, contains('Тип ленты: Шарф-лента'));
      expect(design.visible.summary, contains('150 × 10 см'));
      expect(design.visible.summary, contains('38 см'));
      expect(design.ornLeft, 'e6');
      await _tap(tester, find.text('Тегіс лента'));
      final flat = tester.widget<RibbonPreview>(
        find.byWidgetPredicate((w) => w is RibbonPreview && w.width == 900),
      );
      expect(flat.design.kind, RibbonKind.flat);
      expect(flat.design.ornLeft, 'e6');
      expect(flat.design.mainText, 'Түлек 2027');
      expect(flat.design.name, 'Аружан Қайратқызы');
      expect(flat.design.school, '№75 мектеп');
      expect(flat.design.visible.summary, isNot(contains('150 × 10 см')));
    },
  );

  for (final language in ['kk', 'ru']) {
    testWidgets('STYLE and flat products show their own sizes in $language', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 889);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'language': language});
      await AppState.instance.load();

      for (final (id, expected, unexpected) in [
        ('fab-style', '150 × 10 см', '900 × 100 мм'),
        ('s-lenta', '900 × 100 мм', '150 × 10 см'),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: ProductScreen(
              key: ValueKey(id),
              product: products.singleWhere((product) => product.id == id),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final size = find.textContaining(expected);
        await tester.scrollUntilVisible(
          size,
          350,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(size, findsOneWidget);
        expect(find.textContaining(unexpected), findsNothing);
        expect(
          find.textContaining('38 см'),
          id == 'fab-style' ? findsOneWidget : findsNothing,
        );
      }
    });
  }

  testWidgets('Product selection carries through to the quantity and total', (
    tester,
  ) async {
    await _launch(tester, const Size(375, 812), prefs: {'language': 'ru'});
    final card = find.byType(ProductCard).first;
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    final selected = tester.widget<ProductCard>(card);
    await _tap(tester, card);
    expect(
      tester.widget<ProductScreen>(find.byType(ProductScreen)).product.title,
      selected.title,
    );
    await _tap(
      tester,
      find.descendant(
        of: find.byType(ProductScreen),
        matching: find.byType(FilledButton),
      ),
    );
    final sheet = tester.widget<OrderSheet>(find.byType(OrderSheet));
    expect(sheet.orderTitle, selected.title);
    expect(sheet.productOrder, isTrue);
    expect(sheet.initialQty, 15);
    expect(find.text(tenge(selected.price * 15)), findsOneWidget);
    await _tap(tester, find.byIcon(Icons.add_rounded));
    expect(find.text(tenge(selected.price * 16)), findsOneWidget);
    await _tap(tester, find.byIcon(Icons.remove_rounded));
    expect(find.text(tenge(selected.price * 15)), findsOneWidget);
  });

  testWidgets('Accessory orders start at one and cannot go below one', (
    tester,
  ) async {
    await _launch(tester, const Size(360, 800));
    await _tap(tester, _navItem(2));
    await _tap(tester, find.byType(ProductCard).first);
    final sheet = tester.widget<OrderSheet>(find.byType(OrderSheet));
    expect(sheet.initialQty, 1);
    final minus = find.widgetWithIcon(IconButton, Icons.remove_rounded);
    expect(tester.widget<IconButton>(minus).onPressed, isNull);
    await _tap(tester, find.byIcon(Icons.add_rounded));
    expect(find.text(tenge(sheet.price! * 2)), findsOneWidget);
  });

  testWidgets(
    'Editor updates the 9:1 design and keeps text through keyboard and preset changes',
    (tester) async {
      await _launch(tester, const Size(400, 840), prefs: {'language': 'ru'});
      await _tap(tester, find.byKey(const ValueKey('create')));
      final preview = find.byWidgetPredicate(
        (w) => w is RibbonPreview && w.width == 900,
      );
      final canvas = tester.getSize(preview);
      expect(canvas.aspectRatio, closeTo(9, .001));
      expect(find.byType(RibbonPreview), findsNWidgets(6));
      await _tap(tester, find.text('Текст'));
      await tester.enterText(find.byType(TextFormField).first, 'Түлек 2027');
      tester.view.viewInsets = const FakeViewPadding(bottom: 440);
      await tester.pumpAndSettle();
      expect(find.byType(FloatingNavigation), findsNothing);
      expect(
        tester.widget<RibbonPreview>(preview).design.mainText,
        'Түлек 2027',
      );
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.byType(FloatingNavigation), findsOneWidget);
      await _tap(tester, find.text('Дизайны'));
      await _tap(tester, find.text('02'));
      final design = tester.widget<RibbonPreview>(preview).design;
      expect(design.mainText, 'Түлек 2027');
      expect(design.ornLeft, 'e6');
      expect(design.visible.klass2, isEmpty);
      await _tap(tester, find.text('Текст'));
      expect(find.byType(TextFormField), findsNWidgets(4));
      expect(find.text('Надпись на ленточке узора'), findsNothing);
      await _tap(tester, find.byIcon(Icons.open_in_full_rounded));
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await _tap(tester, find.byType(CloseButton));
      expect(
        tester.widget<RibbonPreview>(preview).design.mainText,
        'Түлек 2027',
      );
    },
  );

  test(
    'Only visible ornament text goes to WhatsApp, form fields and PDF details',
    () {
      const source = RibbonDesign(klass: '9 Б', klass2: 'Сынып');
      expect(source.summary, contains('Сынып'));
      final single = source.copyWith(ornLeft: 'e6');
      expect(single.summary, contains('9 Б'));
      expect(single.summary, isNot(contains('Сынып')));
      expect(single.fields['d_klass2'], isEmpty);
      final plain = single.copyWith(ornLeft: '');
      expect(plain.summary, isNot(contains('9 Б')));
      expect(plain.fields['d_klass'], isEmpty);
      expect(
        plain.visible.detailsFor((s) => s).map((r) => r.$2),
        isNot(contains('Сынып')),
      );
      expect(plain.copyWith(ornLeft: 'e7').summary, contains('Сынып'));
    },
  );

  group('Kazakhstan phone formatting', () {
    final formatter = PhoneInputFormatter();
    TextEditingValue input(String raw) => TextEditingValue(
      text: raw,
      selection: TextSelection.collapsed(offset: raw.length),
    );
    const expected = '+7 701 234 56 78';

    test('Pastes accept local, +7 and 8 prefixes', () {
      for (final number in [
        '7012345678',
        '77012345678',
        '8 (701) 234-56-78',
        '+7 701 234 56 78',
      ]) {
        expect(
          formatter
              .formatEditUpdate(TextEditingValue.empty, input(number))
              .text,
          expected,
          reason: number,
        );
      }
    });

    test('Typing keeps the leading local 7 and the cursor at the end', () {
      for (final number in [
        '7012345678',
        '87012345678',
        '+77012345678',
        '77012345678',
      ]) {
        var value = TextEditingValue.empty;
        for (final digit in number.split('')) {
          value = formatter.formatEditUpdate(
            value,
            input('${value.text}$digit'),
          );
        }
        expect(value.text, expected, reason: number);
        expect(value.selection.extentOffset, expected.length);
      }
    });

    test('Erasing all digits and rejecting another country prefix', () {
      final current = input(expected);
      expect(
        formatter.formatEditUpdate(current, TextEditingValue.empty).text,
        isEmpty,
      );
      expect(
        formatter.formatEditUpdate(current, input('+1 234 567 8900')),
        current,
      );
      expect(
        formatter.formatEditUpdate(current, input('${expected}9')),
        current,
      );
    });
  });
}
