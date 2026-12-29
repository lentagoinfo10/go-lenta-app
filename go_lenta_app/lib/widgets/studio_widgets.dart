import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_state.dart';
import '../data/studio.dart';
import '../screens/product_screen.dart';
import '../services/mobile_sync.dart';
import 'store_image.dart';
import 'order_sheet.dart';

int actualBuild = const int.fromEnvironment('GO_LENTA_BUILD', defaultValue: 11);
Future<void> externalLink(String url) async {
  final uri = Uri.tryParse(url);
  if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

void follow(BuildContext context, Map link) {
  final product = AppState.instance.store.products
      .where((p) => p.id == link['item'])
      .firstOrNull;
  if (product != null) {
    MobileSync.instance.track(AppEvent.view, itemId: product.id);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductScreen(product: product)),
    );
  } else if (AppState.instance.store.studio.enabled('accessories') &&
      AppState.instance.store.accessories.any((a) => a.id == link['item'])) {
    final a = AppState.instance.store.accessories.firstWhere(
      (a) => a.id == link['item'],
    );
    MobileSync.instance.track(AppEvent.view, itemId: a.id);
    showOrderSheet(
      context,
      itemId: a.id,
      orderTitle: a.title,
      price: a.price,
      oldPrice: a.oldPrice,
      productOrder: true,
      initialQty: 1,
    );
  } else if (link['url'] != null) {
    externalLink(link['url']);
  }
}

class StudioGate extends StatefulWidget {
  final Widget child;
  const StudioGate({super.key, required this.child});
  @override
  State<StudioGate> createState() => _StudioGateState();
}

class _StudioGateState extends State<StudioGate> {
  @override
  Widget build(BuildContext context) {
    final studio = AppState.of(context).store.studio, a = studio.app;
    final build = actualBuild;
    final force = (a['minBuild'] ?? 0) > build;
    if (force || a['maintenance'] == true) {
      return Material(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                force
                    ? (studio.kk
                          ? 'Қосымшаны жаңартыңыз'
                          : 'Обновите приложение')
                    : (studio.kk ? 'Техникалық жұмыс' : 'Технические работы'),
              ),
              if (force)
                FilledButton(
                  onPressed: () => externalLink(a['update']),
                  child: Text(studio.kk ? 'Жаңарту' : 'Обновить'),
                ),
            ],
          ),
        ),
      );
    }
    return widget.child;
  }
}

Future<void> checkNotice(
  BuildContext context,
  Studio studio,
  Set<String> seen,
) async {
  if (studio.data.isEmpty || studio.app['maintenance'] == true) return;
  final build = actualBuild;
  if ((studio.app['minBuild'] ?? 0) > build) return;
  final prefs = await SharedPreferences.getInstance();
  final city = (prefs.getString('order.city') ?? '').trim().toLowerCase();
  final list = [
    if ((studio.app['latestBuild'] ?? 0) > build &&
        (studio.app['update'] ?? '') != '')
      {
        'from': 'update-${studio.app['latestBuild']}',
        'kk': 'Жаңа нұсқа шықты',
        'ru': 'Доступна новая версия',
        'url': studio.app['update'],
      },
    ...studio
        .rows('notices')
        .where(
          (r) =>
              r['kind'] == 'Pop-up' &&
              Studio.active(r) &&
              ((r['city'] ?? '') == '' ||
                  r['city'].toString().trim().toLowerCase() == city),
        ),
  ];
  for (final r in list) {
    final key = 'notice.${r['from']}.${r['kk']}';
    if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (prefs.getBool(key) == true || !seen.add(key)) continue;
    await prefs.setBool(key, true);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(studio.brand),
        content: Text(studio.localized(r)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(studio.kk ? 'Жабу' : 'Закрыть'),
          ),
          if ((r['item'] ?? '') != '' || (r['url'] ?? '') != '')
            FilledButton(
              onPressed: () {
                Navigator.pop(c);
                follow(context, r);
              },
              child: Text(studio.kk ? 'Ашу' : 'Открыть'),
            ),
        ],
      ),
    );
    break;
  }
}

class Extras extends StatelessWidget {
  final String item;
  const Extras(this.item, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppState.of(context).store,
        remote = s.studio,
        r = remote.options(item);
    if (r.isEmpty) return const SizedBox.shrink();
    final ids = r['related'].toString().split(',').map((x) => x.trim()).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((r['badge'] ?? '') != '') Chip(label: Text(r['badge'])),
        Text('${remote.kk ? "Қалдық" : "В наличии"} · ${r["stock"]}'),
        if ((r['photos'] as List?)?.isNotEmpty == true)
          SizedBox(
            height: 160,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final img in r['photos'])
                  SizedBox(
                    width: 180,
                    child: StoreImage(img, fit: BoxFit.contain),
                  ),
              ],
            ),
          ),
        if ((r['video'] ?? '') != '')
          TextButton.icon(
            onPressed: () => externalLink(r['video']),
            icon: const Icon(Icons.play_circle),
            label: Text(remote.kk ? 'Бейне' : 'Видео'),
          ),
        if (remote.enabled('accessories'))
          for (final a in s.accessories.where((a) => ids.contains(a.id)))
            TextButton(
              onPressed: () => follow(context, {'item': a.id}),
              child: Text(a.title),
            ),
        for (final p in s.products.where(
          (p) => ids.contains(p.id) && p.id != item,
        ))
          TextButton(
            onPressed: () => follow(context, {'item': p.id}),
            child: Text(p.title),
          ),
      ],
    );
  }
}
