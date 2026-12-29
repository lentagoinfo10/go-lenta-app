import 'package:flutter_test/flutter_test.dart';
import 'package:go_lenta/data/studio.dart';
import 'package:go_lenta/services/design_pdf.dart';
import 'package:go_lenta/services/whatsapp.dart';
import 'package:go_lenta/widgets/ribbon_preview.dart';

void main() {
  test(
    'Discount applies to the base unit, delivery once to the whole order',
    () {
      const studio = Studio({
        'rules': [
          {'item': '', 'min': 10, 'percent': 15, 'price': 0, 'code': 'SALE'},
          {'item': 'design-scarf', 'min': 5, 'price': 900, 'code': ''},
        ],
      });
      const design = RibbonDesign(
        kind: RibbonKind.scarf,
        custom: {
          0: {'kind': 'Мата', 'extra': 100},
        },
      );
      final unit =
          studio.unit('design-scarf', 10, 990, ' sale ') + design.surcharge;
      expect(unit, 942);
      final order = DesignPdfInfo(
        design: design,
        ribbon: null,
        customerName: '',
        city: '',
        phone: '',
        comment: '',
        quantity: 10,
        price: unit,
        shipping: 200,
      );
      expect(order.total, 9620);
      final message = orderMessage(
        product: 'Шарф',
        quantity: 10,
        price: unit,
        shipping: 200,
        name: '',
        city: '',
        phone: '',
        kk: true,
      );
      expect(message, contains('Жеткізу — 200 ₸'));
      expect(message, contains('Жалпы сома — 9 620 ₸'));
      expect(message, isNot(contains('9 420 ₸')));
    },
  );

  test('Catalog orders retain their previous total when delivery is free', () {
    final regular = productOrderMessage(
      title: 'Лента',
      price: 990,
      quantity: 2,
    );
    expect(regular, endsWith('Итого — 1 980 ₸'));
    expect(regular, isNot(contains('Доставка')));
    final paid = productOrderMessage(
      title: 'Лента',
      price: 990,
      quantity: 2,
      shipping: 500,
    );
    expect(paid, endsWith('Доставка — 500 ₸\nИтого — 2 480 ₸'));
  });
}
