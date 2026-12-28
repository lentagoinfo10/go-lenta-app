import 'package:flutter/material.dart';
import '../app_state.dart';
import '../services/mobile_sync.dart';
import '../l10n.dart';
import '../widgets/order_sheet.dart';
import '../widgets/product_card.dart';
import '../widgets/theme_lang_buttons.dart';

class AccessoriesScreen extends StatefulWidget {
  const AccessoriesScreen({super.key});
  @override
  State<AccessoriesScreen> createState() => _AccessoriesScreenState();
}

class _AccessoriesScreenState extends State<AccessoriesScreen> {
  int _filter = 0;
  @override
  Widget build(BuildContext context) {
    String t(String key) => L10n.t(context, key);
    final items = AppState.of(context).store.accessories
        .where((a) => _filter == 0 || a.group == _filter + 4)
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Аксессуары')),
        actions: const [ThemeLangButtons()],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: CategoryStrip(
                    items: [
                      'Все',
                      'Колокольчики',
                      'Банты',
                      'Погоны',
                    ].map(t).toList(),
                    selected: _filter,
                    onChange: (i) => setState(() => _filter = i),
                  ),
                ),
                if (items.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        t('В этой категории пока нет товаров'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ProductGrid(
                  count: items.length,
                  builder: (context, i) {
                    final item = items[i];
                    return ProductCard(
                      title: t(item.title),
                      image: item.image,
                      price: item.price,
                      oldPrice: item.oldPrice,
                      onTap: () {
                        MobileSync.instance.track(
                          AppEvent.view,
                          itemId: item.id,
                        );
                        showOrderSheet(
                          context,
                          itemId: item.id,
                          orderTitle: item.title,
                          price: item.price,
                          oldPrice: item.oldPrice,
                          productOrder: true,
                          initialQty: 1,
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
