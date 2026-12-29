import '../widgets/studio_widgets.dart';
import 'package:flutter/material.dart';
import '../app_state.dart';
import '../data/catalog.dart';
import '../data/scarf.dart';
import '../l10n.dart';
import '../widgets/order_sheet.dart';
import '../widgets/panel.dart';
import '../widgets/promo_carousel.dart';
import '../widgets/store_image.dart';
import '../widgets/theme_lang_buttons.dart';

class ProductScreen extends StatelessWidget {
  const ProductScreen({super.key, required this.product});
  final Product product;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    String t(String key) => L10n.t(context, key);
    final store = AppState.of(context).store;
    final product = store.revision == 0
        ? this.product
        : store.products.where((p) => p.id == this.product.id).firstOrNull;
    if (product == null) {
      return Scaffold(
        appBar: AppBar(title: Text(t('Каталог'))),
        body: Center(child: Text(t('Товар больше не доступен'))),
      );
    }
    final title = t(product.title);
    final size = product.isScarf ? scarfSize : t(ribbonSize);
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Каталог'), style: theme.textTheme.titleMedium),
        actions: const [ThemeLangButtons()],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                Semantics(
                  label: t('Увеличить фото'),
                  button: true,
                  child: GestureDetector(
                    onTap: () => showDialog<void>(
                      context: context,
                      useSafeArea: false,
                      builder: (context) => Dialog.fullscreen(
                        backgroundColor: Colors.black,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            InteractiveViewer(
                              minScale: 1,
                              maxScale: 5,
                              child: StoreImage(
                                product.image,
                                fit: BoxFit.contain,
                              ),
                            ),
                            const Positioned(
                              right: 12,
                              top: 8,
                              child: SafeArea(
                                child: CloseButton(color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        children: [
                          ColoredBox(
                            color: colors.surfaceContainerLow,
                            child: SizedBox(
                              width: double.infinity,
                              height: (MediaQuery.sizeOf(context).height * .43)
                                  .clamp(280.0, 480.0),
                              child: StoreImage(
                                product.image,
                                fit: BoxFit.contain,
                                semanticLabel: title,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 12,
                            right: 12,
                            child: CircleAvatar(
                              backgroundColor: colors.surface,
                              foregroundColor: colors.onSurface,
                              radius: 19,
                              child: const Icon(
                                Icons.zoom_in_rounded,
                                size: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(t(product.category), style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                Text(title, style: theme.textTheme.headlineMedium),
                Extras(product.id),
                const SizedBox(height: 8),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  children: [
                    Text(
                      product.priceText,
                      style: theme.textTheme.titleMedium!.copyWith(
                        fontSize: 21,
                        color: colors.primary,
                      ),
                    ),
                    if (product.oldPrice > product.price)
                      Text(
                        product.oldPriceText,
                        style: TextStyle(
                          decoration: TextDecoration.lineThrough,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    Text(t('за выпускника'), style: theme.textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 20),
                for (final block in [
                  ('Входит', product.includes, Icons.done_rounded),
                  (
                    'В подарок',
                    [
                      ...product.gifts,
                      commonBonuses[0],
                      if (store.shipping == 0) commonBonuses[1],
                    ],
                    Icons.card_giftcard_outlined,
                  ),
                ]) ...[
                  AppPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t(block.$1), style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        for (final item in block.$2)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(block.$3, size: 19, color: colors.primary),
                                const SizedBox(width: 12),
                                Expanded(child: Text(t(item))),
                              ],
                            ),
                          ),
                        if (block.$1 == 'Входит' && product.note != null)
                          Text(
                            t(product.note!),
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                const Divider(),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: Text(
                    t('Как оформить'),
                    style: theme.textTheme.titleMedium,
                  ),
                  children: [
                    for (final s in steps.entries)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          s.key == 'Доставка' && store.deliveryInfo.isNotEmpty
                              ? store.deliveryInfo
                              : t(s.value),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                  ],
                ),
                Text(
                  '${t("Размер ленты:")} $size',
                  style: theme.textTheme.bodySmall,
                ),
                if (product.isScarf)
                  Text(
                    '${t("Область печати")} · ${t(scarfPrint)}',
                    style: theme.textTheme.bodySmall,
                  ),
                if (store.banners.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(t('Акции'), style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  PromoCarousel(
                    key: ValueKey((
                      store.revision,
                      store.banners.map((p) => p.id).join(','),
                    )),
                    promos: store.banners,
                    height: 148,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => showOrderSheet(
                  context,
                  itemId: product.id,
                  orderTitle: product.title,
                  price: product.price,
                  oldPrice: product.oldPrice,
                  category: product.category,
                  includes: product.includes,
                  productOrder: true,
                ),
                child: Text(
                  '${t("Заказать")}   ·   ${product.priceText}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
