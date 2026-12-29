import 'package:url_launcher/url_launcher.dart';

import '../data/catalog.dart';
import '../app_state.dart';

/// Открывает WhatsApp с готовым сообщением менеджеру.
Future<bool> openWhatsApp(String message) async {
  final uri = Uri.https('wa.me', '/${AppState.instance.store.whatsapp}', {
    'text': message,
  });
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Открывает любую ссылку во внешнем приложении.
Future<bool> openUrl(String url) async {
  try {
    return await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    return false;
  }
}

Future<bool> callManager() async {
  final uri = Uri.parse('tel:+${AppState.instance.store.whatsapp}');
  try {
    return await launchUrl(uri);
  } catch (_) {
    return false;
  }
}

String productOrderMessage({
  String? category,
  required String title,
  int? price,
  int? oldPrice,
  List<String> includes = const [],
  required int quantity,
  int shipping = 0,
  bool kk = false,
}) {
  final head = (category == null || category.isEmpty)
      ? title
      : '$category — $title';
  return [
    kk
        ? 'Сәлеметсіз бе! GO LENTA-дан тапсырыс бергім келеді.'
        : 'Здравствуйте! Хочу сделать заказ в GO LENTA.',
    '',
    head,
    if (price != null) ...[
      '${kk ? "Бір данасы" : "За штуку"} — ${tenge(price)}',
      if (oldPrice != null && oldPrice > price)
        '${kk ? "Бұрынғы бағасы" : "Старая цена"} — ${tenge(oldPrice)}',
    ],
    if (includes.isNotEmpty)
      '${kk ? "Құрамы" : "В комплекте"} — ${includes.join(", ")}',
    '${kk ? "Саны" : "Количество"} — $quantity',
    if (shipping > 0) '${kk ? "Жеткізу" : "Доставка"} — ${tenge(shipping)}',
    if (price != null)
      '${kk ? "Жалпы сома" : "Итого"} — ${tenge(price * quantity + shipping)}',
  ].join('\n');
}

String orderMessage({
  required String product,
  int? price,
  required int quantity,
  int shipping = 0,
  required String name,
  required String city,
  required String phone,
  String? comment,
  String? design,
  bool kk = false,
}) {
  return [
    productOrderMessage(
      title: product,
      price: price,
      quantity: quantity,
      shipping: shipping,
      kk: kk,
    ),
    '',
    '${kk ? "Аты-жөнім" : "Имя"} — $name',
    '${kk ? "Қала" : "Город"} — $city',
    'Телефон — $phone',
    if (design != null && design.trim().isNotEmpty) ...['', design.trim()],
    if (comment != null && comment.trim().isNotEmpty)
      '\n${kk ? "Қосымша ақпарат" : "Комментарий"} — ${comment.trim()}',
  ].join('\n');
}
