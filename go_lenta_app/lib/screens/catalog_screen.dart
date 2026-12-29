import '../widgets/store_image.dart';
import 'package:flutter/material.dart';
import '../app_state.dart';
import '../data/catalog.dart';
import '../l10n.dart';
import '../services/mobile_sync.dart';
import '../widgets/company_info.dart';
import '../widgets/product_card.dart';
import '../widgets/panel.dart';
import '../widgets/promo_carousel.dart';
import '../widgets/theme_lang_buttons.dart';
import 'product_screen.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, required this.onOpenDesigner});
  final VoidCallback onOpenDesigner;
  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

enum _Sort { featured, low, high, discount }

class _CatalogScreenState extends State<CatalogScreen> {
  final _pages = PageController();
  int _category = 0;
  _Sort _sort = _Sort.featured;
  static const _sortNames = [
    'По умолчанию',
    'Сначала дешевле',
    'Сначала дороже',
    'Сначала со скидкой',
  ];
  Future<void> _chooseSort() async {
    final choice = await showModalBottomSheet<_Sort>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                L10n.t(context, 'Сортировка'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            for (final sort in _Sort.values)
              ListTile(
                title: Text(L10n.t(context, _sortNames[sort.index])),
                selected: _sort == sort,
                trailing: _sort == sort
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(context, sort),
              ),
          ],
        ),
      ),
    );
    if (mounted && choice != null) setState(() => _sort = choice);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _selectCategory(int index) {
    if (_category == index) return;
    if (MediaQuery.disableAnimationsOf(context) ||
        (index - _category).abs() > 1) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }
  }

  List<Product> _productsFor(String category, Map? custom) {
    final s = AppState.of(context).store;
    final ids = custom?['products']
        .toString()
        .split(',')
        .map((x) => x.trim())
        .toSet();
    final items = s.products
        .where((p) => ids?.contains(p.id) ?? (p.category == category))
        .toList();
    switch (_sort) {
      case _Sort.featured:
        break;
      case _Sort.low:
        items.sort((a, b) => a.price.compareTo(b.price));
      case _Sort.high:
        items.sort((a, b) => b.price.compareTo(a.price));
      case _Sort.discount:
        items.sort((a, b) => b.discount.compareTo(a.discount));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = AppState.of(context).store;
    final shortScreen = MediaQuery.sizeOf(context).height < 510;
    final designer = store.studio.nav.contains(1);
    final extra = store.studio
        .rows('categories')
        .where((r) => (r[store.studio.kk ? 'name' : 'ru'] ?? '') != '')
        .toList();
    final extraLabels = [
      for (final row in extra) row[store.studio.kk ? 'name' : 'ru'] as String,
    ];
    final labels = L10n.isKk(context)
        ? const ['9–11 сынып', '4 сынып', 'Сәтен', 'Мата']
        : const ['9–11 класс', '4 класс', 'Сатин', 'Ткань'];
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if ((store.studio.app['logo'] ?? '') != '')
                SizedBox.square(
                  dimension: 28,
                  child: StoreImage(
                    store.studio.app['logo'],
                    fit: BoxFit.contain,
                  ),
                )
              else
                Icon(
                  Icons.school_rounded,
                  size: 27,
                  color: theme.colorScheme.onSurface,
                ),
              const SizedBox(width: 9),
              Text(
                store.studio.brand,
                style: theme.textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  letterSpacing: .45,
                ),
              ),
            ],
          ),
        ),
        actions: const [ThemeLangButtons()],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: NestedScrollView(
              key: const PageStorageKey('catalog'),
              headerSliverBuilder: (context, _) => [
                if (!shortScreen && store.studio.enabled('home'))
                  SliverLayoutBuilder(
                    builder: (context, constraints) => SliverToBoxAdapter(
                      child: PromoCarousel(
                        key: ValueKey((
                          store.revision,
                          store.home.map((p) => p.id).join(','),
                        )),
                        promos: store.home,
                        firstSlide: _Cover(onDesign: widget.onOpenDesigner),
                        height:
                            ((constraints.crossAxisExtent - 32) * .61).clamp(
                              224.0,
                              320.0,
                            ) +
                            12,
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      shortScreen ? 0 : 6,
                      10,
                      0,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            L10n.t(context, 'Каталог'),
                            style: theme.textTheme.headlineSmall,
                          ),
                        ),
                        if (shortScreen && designer)
                          TextButton.icon(
                            key: const ValueKey('create'),
                            onPressed: widget.onOpenDesigner,
                            icon: const Icon(Icons.draw_outlined, size: 19),
                            label: Text(L10n.t(context, 'Свой дизайн')),
                          ),
                        IconButton(
                          tooltip: L10n.t(context, 'Сортировка'),
                          onPressed: _chooseSort,
                          color: _sort == _Sort.featured
                              ? theme.colorScheme.onSurface
                              : theme.colorScheme.primary,
                          icon: const Icon(Icons.tune_rounded, size: 23),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              body: Column(
                children: [
                  CategoryStrip(
                    items: [...labels, ...extraLabels],
                    selected: _category.clamp(
                      0,
                      labels.length + extra.length - 1,
                    ),
                    onChange: _selectCategory,
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: categories.length + extra.length,
                      onPageChanged: (index) =>
                          setState(() => _category = index),
                      itemBuilder: (context, index) => _categoryPage(
                        context,
                        index < categories.length
                            ? categories[index]
                            : extraLabels[index - categories.length],
                        index < categories.length
                            ? null
                            : extra[index - categories.length],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryPage(BuildContext context, String category, Map? custom) {
    final theme = Theme.of(context);
    final store = AppState.of(context).store;
    final items = _productsFor(category, custom);
    final bannersKey = ValueKey((
      store.revision,
      store.banners.map((p) => p.id).join(','),
    ));
    return CustomScrollView(
      key: PageStorageKey((category, custom?['products'])),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 2),
            child: Text(
              custom == null
                  ? L10n.t(context, categoryHints[category]!)
                  : category,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ),
        if (items.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Text(
                L10n.t(context, 'В этой категории пока нет товаров'),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        if (store.studio.app['promoFirst'] == true && store.banners.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: PromoCarousel(
                key: bannersKey,
                promos: store.banners,
                height: 148,
              ),
            ),
          ),
        ProductGrid(
          count: items.length,
          builder: (context, i) {
            final product = items[i];
            return ProductCard(
              title: L10n.t(context, product.title),
              price: product.price,
              oldPrice: product.oldPrice,
              image: product.image,
              onTap: () {
                MobileSync.instance.track(AppEvent.view, itemId: product.id);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProductScreen(product: product),
                  ),
                );
              },
            );
          },
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (store.banners.isNotEmpty &&
                    store.studio.app['promoFirst'] != true) ...[
                  Text(
                    L10n.t(context, 'Акции'),
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  PromoCarousel(
                    key: bannersKey,
                    promos: store.banners,
                    height: 148,
                  ),
                  const SizedBox(height: 24),
                ],
                if (store.studio.enabled('info')) const CompanyInfo(),
                if (store.studio.nav.contains(1)) ...[
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: widget.onOpenDesigner,
                    icon: const Icon(Icons.draw_outlined, size: 19),
                    label: Text(L10n.t(context, 'Создать свой дизайн')),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.onDesign});
  final VoidCallback onDesign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kk = L10n.isKk(context);
    final prices = AppState.of(context).store.products.map((p) => p.price);
    final minimum = prices.isEmpty
        ? null
        : tenge(prices.reduce((a, b) => a < b ? a : b));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: AppPanel(
        radius: 24,
        padding: EdgeInsets.zero,
        child: LayoutBuilder(
          builder: (context, c) {
            final width = c.maxWidth;
            final photoWidth = (width * .54).clamp(130.0, 290.0);
            final size = (width * .081).clamp(22.0, 38.0);
            return Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(color: Color(0xFF0D1018)),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: photoWidth,
                  child: Image.asset(
                    'assets/img/hero-golenta-3.webp',
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -.28),
                    cacheWidth: 800,
                    semanticLabel: kk
                        ? 'Түлек ленталары'
                        : 'Выпускники в лентах',
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFF0D1018),
                          Color(0xFF0D1018),
                          Color(0xFA0D1018),
                          Color(0x900D1018),
                          Color(0x000D1018),
                        ],
                        stops: [0, .37, .462, .53, .67],
                      ),
                    ),
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(-.94, 1.5),
                        radius: 1.1,
                        colors: [Color(0xB01854DF), Color(0x00123B99)],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(child: CustomPaint(painter: _Rings())),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (width * .61).clamp(202.0, 320.0),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      width < 330 ? 16 : 20,
                      14,
                      0,
                      14,
                    ),
                    child: SizedBox(
                      width: width * .51,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.circle,
                                size: 7,
                                color: Color(0xFF5089FF),
                              ),
                              SizedBox(width: 8),
                              Text(
                                '2027',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  color: Color(0xFFD2DDFF),
                                  fontSize: 12,
                                  letterSpacing: 1.6,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              kk ? 'Түлек\nленталары' : 'Выпускные\nленты',
                              style: theme.textTheme.displaySmall!.copyWith(
                                color: Colors.white,
                                fontSize: size,
                                height: 1.12,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -1.1,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (minimum != null)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                kk ? '$minimum бастап' : 'от $minimum',
                                style: theme.textTheme.bodyMedium!.copyWith(
                                  color: const Color(0xFFD1D6E4),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          if (AppState.of(
                            context,
                          ).store.studio.nav.contains(1)) ...[
                            const SizedBox(height: 18),
                            FilledButton(
                              key: const ValueKey('create'),
                              onPressed: onDesign,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      kk ? 'Өз дизайным' : 'Свой дизайн',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  const Icon(
                                    Icons.north_east_rounded,
                                    size: 17,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Rings extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x1D799AFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    final origin = Offset(size.width * .18, size.height * 1.25);
    for (final r in [.48, .62, .76]) {
      canvas.drawArc(
        Rect.fromCircle(center: origin, radius: r * size.height),
        -3.14,
        2.95,
        false,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_Rings oldDelegate) => false;
}
