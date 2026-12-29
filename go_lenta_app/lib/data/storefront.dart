import 'studio.dart';
import 'catalog.dart' as catalog;
import 'promos.dart' as ads;

/// A complete localized snapshot. Empty lists are intentional; the bundled
/// catalog is used only before the first valid snapshot is available.
class Storefront {
  const Storefront({
    this.studio = const Studio(),
    this.revision = 0,
    this.products = catalog.products,
    this.accessories = catalog.accessories,
    this.home = ads.homePromos,
    this.banners = ads.promoBanners,
    this.whatsapp = catalog.whatsAppNumber,
    this.address = catalog.address,
    this.hours = catalog.workingHours,
    this.flatPrice = 990,
    this.scarfPrice = 990,
  });

  final Studio studio;
  final int revision, flatPrice, scarfPrice;
  final List<catalog.Product> products;
  final List<catalog.Accessory> accessories;
  final List<ads.Promo> home, banners;
  final String whatsapp, address, hours;

  int get shipping => studio.app['shipping'] as int? ?? 0;
  String get deliveryInfo {
    final note = studio.text(studio.app, 'delivery').trim();
    final fee = shipping == 0 ? '' : catalog.tenge(shipping);
    return [if (note.isNotEmpty) note, if (fee.isNotEmpty) fee].join(' · ');
  }

  String get phone => whatsapp.length == 11
      ? '+${whatsapp[0]} ${whatsapp.substring(1, 4)} ${whatsapp.substring(4, 7)} ${whatsapp.substring(7, 9)} ${whatsapp.substring(9)}'
      : '+$whatsapp';

  static final _id = RegExp(r'^[a-zA-Z0-9_-]+$');
  static final _photo = RegExp(
    r'^(assets/img/|/uploads/)[a-zA-Z0-9_-]+\.(webp|png|jpe?g)$',
    caseSensitive: false,
  );

  factory Storefront.fromJson(Map<String, dynamic> data, {required bool kk}) {
    String text(Map row, String key) {
      final localized = row['${key}Kk'] as String?;
      return kk && localized != null && localized.isNotEmpty
          ? localized
          : row[key] as String;
    }

    List<String> lines(Map row, String key) {
      final translated = row['${key}Kk'] as List?;
      final entries = kk && translated != null && translated.isNotEmpty
          ? translated
          : row[key] as List;
      return List<String>.from(entries);
    }

    int amount(Object? value) {
      if (value is! int || value < 1) {
        throw const FormatException('Invalid amount');
      }
      return value;
    }

    final products = <catalog.Product>[];
    final accessories = <catalog.Accessory>[];
    for (final row in (data['products'] as List).cast<Map>()) {
      if (row['visible'] == false) continue;
      final id = row['id'] as String;
      final cat = row['category'] as int;
      final image = row['image'] as String;
      final price = amount(row['price']);
      final oldPrice = amount(row['oldPrice']);
      final title = text(row, 'title');
      if (!_id.hasMatch(id) ||
          !_photo.hasMatch(image) ||
          cat < 0 ||
          cat > 7 ||
          title.isEmpty) {
        throw const FormatException('Invalid product');
      }
      if (cat >= 4) {
        accessories.add(
          catalog.Accessory(
            id: id,
            category: cat,
            image: image,
            title: title,
            price: price,
            oldPrice: oldPrice,
          ),
        );
      } else {
        final note = text(row, 'note');
        products.add(
          catalog.Product(
            id: id,
            category: catalog.categories[cat],
            title: title,
            image: image,
            price: price,
            oldPrice: oldPrice,
            includes: lines(row, 'includes'),
            gifts: lines(row, 'gifts'),
            note: note.isEmpty ? null : note,
          ),
        );
      }
    }
    final remote = Studio(data['studio'] as Map? ?? const {}, kk);
    final home = <ads.Promo>[ads.homePromos.first];
    final banners = <ads.Promo>[];
    for (final row in (data['promos'] as List).cast<Map>()) {
      if (row['visible'] == false) continue;
      final link = remote
          .rows('links')
          .where((r) => r['banner'] == row['id'])
          .firstOrNull;
      if (link != null && !Studio.active(link)) continue;
      final hero = row['placement'] == 'home';
      final image = row['image'] as String;
      if (image.isNotEmpty && !_photo.hasMatch(image)) {
        throw const FormatException('Invalid banner');
      }
      final list = hero ? home : banners;
      final shipping = remote.app['shipping'] as int? ?? 0;
      final title = text(row, 'title');
      final subtitle = text(row, 'subtitle');
      // Replace only the bundled free-shipping copy, keeping custom promotions.
      final paid = shipping > 0;
      final defaultHeadline =
          row['id'] == 'promo-3' &&
          title == (kk ? 'Тегін жеткізу' : 'Бесплатная доставка');
      final defaultCaption =
          row['id'] == 'home-3' &&
          subtitle ==
              (kk ? 'Әр тапсырысқа тегін' : 'Бесплатно к каждому заказу');
      final templates = hero ? ads.homePromos : ads.promoBanners;
      final index = int.tryParse((row['id'] as String).split('-').last);
      final template =
          templates[(index == null ? list.length : index - (hero ? 0 : 1)) %
              templates.length];
      list.add(
        ads.Promo(
          id: row['id'],
          link: link,
          title: paid && defaultHeadline
              ? '${kk ? 'Жеткізу' : 'Доставка'} · ${catalog.tenge(shipping)}'
              : title,
          subtitle: paid && defaultCaption ? catalog.tenge(shipping) : subtitle,
          badge: text(row, 'badge'),
          icon: template.icon,
          colors: template.colors,
          image: image.isEmpty ? null : image,
        ),
      );
    }
    final settings = data['settings'] as Map;
    final phone = settings['whatsapp'] as String;
    if (!RegExp(r'^[0-9]{7,15}$').hasMatch(phone)) {
      throw const FormatException('Invalid number');
    }
    return Storefront(
      revision: data['revision'] as int,
      products: products,
      accessories: accessories,
      home: home,
      studio: remote,
      banners: remote.enabled('banners') ? banners : const [],
      whatsapp: phone,
      address: text(settings, 'address'),
      hours: text(settings, 'hours'),
      flatPrice: amount(settings['flatPrice']),
      scarfPrice: amount(settings['scarfPrice']),
    );
  }
}
