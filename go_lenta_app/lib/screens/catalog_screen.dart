import 'package:flutter/material.dart';

import '../data/catalog.dart';
import '../data/promos.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/company_info.dart';
import '../widgets/product_card.dart';
import '../widgets/promo_carousel.dart';
import '../widgets/theme_lang_buttons.dart';
import 'product_screen.dart';

class CatalogScreen extends StatelessWidget {
  const CatalogScreen({super.key, required this.onOpenDesigner});

  final VoidCallback onOpenDesigner;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: categories.length,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            const SliverToBoxAdapter(child: _HeroHeader()),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: PromoCarousel(promos: homePromos, height: 136),
              ),
            ),
            const SliverToBoxAdapter(child: _StatsRow()),
            SliverPersistentHeader(
              pinned: true,
              delegate: _PinnedTabBar(
                tabBar: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelColor: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.goldLight
                      : AppColors.navy,
                  unselectedLabelColor: AppColors.muted,
                  indicatorColor: AppColors.gold,
                  indicatorWeight: 3,
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                  tabs: [
                    for (final category in categories)
                      Tab(text: L10n.t(context, category)),
                  ],
                ),
                color: Theme.of(context).scaffoldBackgroundColor,
              ),
            ),
          ],
          body: TabBarView(
            children: [
              for (final category in categories)
                _CategoryTab(
                  key: PageStorageKey(category),
                  category: category,
                  onOpenDesigner: onOpenDesigner,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Прилипающая строка категорий: остаётся наверху, когда шапка уезжает вверх.
class _PinnedTabBar extends SliverPersistentHeaderDelegate {
  const _PinnedTabBar({required this.tabBar, required this.color});

  final TabBar tabBar;
  final Color color;

  @override
  double get minExtent => 48;

  @override
  double get maxExtent => 48;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Material(
      color: color,
      child: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: tabBar,
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedTabBar oldDelegate) =>
      oldDelegate.tabBar != tabBar || oldDelegate.color != color;
}

/// Шапка: логотип, слоган и быстрые переключатели.
class _HeroHeader extends StatelessWidget {
  const _HeroHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navyDeep, AppColors.navy],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Image.asset(
                    'assets/img/logo-white.png',
                    height: 26,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Text(
                      'GO LENTA',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  const Spacer(),
                  const ThemeLangButtons(color: Colors.white),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: AppColors.goldLight,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      L10n.t(context, 'Яркий финал школьных лет!'),
                      style: const TextStyle(
                        color: AppColors.goldLight,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 14, 20, 10),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: stats.entries
            .map(
              (entry) => Expanded(
                child: Column(
                  children: [
                    Text(
                      L10n.t(context, entry.key),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? AppColors.goldLight
                            : AppColors.navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      L10n.t(context, entry.value),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _CategoryTab extends StatelessWidget {
  const _CategoryTab({
    super.key,
    required this.category,
    required this.onOpenDesigner,
  });

  final String category;
  final VoidCallback onOpenDesigner;

  @override
  Widget build(BuildContext context) {
    final items = productsOf(category);
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
            child: Text(
              L10n.t(context, categoryHints[category] ?? ''),
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.62,
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              final product = items[index];
              return ProductCard(
                product: product,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProductScreen(product: product),
                  ),
                ),
              );
            }, childCount: items.length),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(
              L10n.t(context, 'Акции'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: PromoCarousel(
              promos: promoBanners,
              height: 128,
            ),
          ),
        ),
        const SliverToBoxAdapter(child: CompanyInfo()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: FilledButton.icon(
              onPressed: onOpenDesigner,
              icon: const Icon(Icons.brush_outlined, size: 18),
              label: Text(L10n.t(context, 'Создать свой дизайн')),
            ),
          ),
        ),
      ],
    );
  }
}
