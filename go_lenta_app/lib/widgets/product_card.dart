import 'package:flutter/material.dart';
import '../data/catalog.dart';
import '../theme.dart';
import 'panel.dart';
import 'store_image.dart';

/// An adaptive product shelf. Never estimate a fixed height for translated text.
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.count, required this.builder});
  final int count;
  final IndexedWidgetBuilder builder;
  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, c) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final width = c.crossAxisExtent;
      final columns = ((width - 24) / (142 * scale.clamp(1.0, 2.0)))
          .floor()
          .clamp(1, 4);
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        sliver: SliverList.builder(
          itemCount: (count / columns).ceil(),
          itemBuilder: (context, row) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < columns; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: row * columns + i < count
                        ? builder(context, row * columns + i)
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.title,
    required this.image,
    required this.price,
    required this.oldPrice,
    required this.onTap,
  });
  final String title, image;
  final int price, oldPrice;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sale = oldPrice > price;
    return Semantics(
      button: true,
      onTap: onTap,
      child: AppPanel(
        padding: EdgeInsets.zero,
        radius: 20,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _ProductPhoto(image),
                      if (sale)
                        Positioned(
                          left: 10,
                          top: 10,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: blueFill,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0x404E85FF),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(8, 3, 8, 4),
                              child: Text(
                                '−${((1 - price / oldPrice) * 100).round()}%',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.3,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            tenge(price),
                            style: theme.textTheme.titleMedium!.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (sale)
                            Text(
                              tenge(oldPrice),
                              style: theme.textTheme.bodySmall!.copyWith(
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onTap, excludeFromSemantics: true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Frame the product between the headings and footnotes printed on the
/// original 2:3 studio posters. The detail view retains the full artwork.
class _ProductPhoto extends StatelessWidget {
  const _ProductPhoto(this.asset);
  final String asset;

  @override
  Widget build(BuildContext context) {
    if (asset.startsWith('/uploads/')) {
      return StoreImage(
        asset,
        fit: BoxFit.cover,
        cacheWidth: 800,
        excludeFromSemantics: true,
      );
    }
    final photo = asset.endsWith('item-atauly-lenta.webp')
        ? 'assets/img/combo-atauly.webp'
        : asset;
    final (top, bottom) = switch (photo.split('/').last) {
      'combo-atauly.webp' => (0.115, 0.115 + 2 / 3),
      'c4-atauly.webp' => (0.345, 0.765),
      'item-bant-pair.webp' || 'item-babochka.webp' => (0.44, 0.92),
      'item-bell-std.webp' ||
      'item-pogon-name.webp' ||
      'item-pogon-std.webp' => (0.385, 0.96),
      final s when s.startsWith('item-') => (0.34, 0.94),
      final s when s.startsWith('fabric-') || s.startsWith('satin-') => (
        0.22,
        0.85,
      ),
      final s when s.startsWith('c4-') => (0.29, 0.77),
      _ => (0.295, 0.70),
    };
    final height = bottom - top;
    return ClipRect(
      child: FractionallySizedBox(
        widthFactor: 2 / 3 / height,
        heightFactor: 1 / height,
        alignment: Alignment(0, 2 * top / (1 - height) - 1),
        child: Image.asset(
          photo,
          fit: BoxFit.cover,
          cacheWidth: 800,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}

class CategoryStrip extends StatefulWidget {
  const CategoryStrip({
    super.key,
    required this.items,
    required this.selected,
    required this.onChange,
  });
  final List<String> items;
  final int selected;
  final ValueChanged<int> onChange;

  @override
  State<CategoryStrip> createState() => _CategoryStripState();
}

class _CategoryStripState extends State<CategoryStrip> {
  final _selectedKey = GlobalKey();

  @override
  void didUpdateWidget(CategoryStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _selectedKey.currentContext;
      if (target == null) return;
      // Reveal the active chip after swiping, without moving the vertical list.
      Scrollable.of(target, axis: Axis.horizontal).position.ensureVisible(
        target.findRenderObject()!,
        alignment: .5,
        duration: MediaQuery.disableAnimationsOf(target)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final selected = widget.selected;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Semantics(
              selected: i == selected,
              button: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => widget.onChange(i),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Center(
                    child: AnimatedContainer(
                      duration: Duration(
                        milliseconds: MediaQuery.disableAnimationsOf(context)
                            ? 0
                            : 180,
                      ),
                      decoration: BoxDecoration(
                        color: i == selected
                            ? cobalt
                            : theme.colorScheme.surface,
                        border: Border.all(
                          color: i == selected
                              ? const Color(0xFF4177F6)
                              : theme.colorScheme.outlineVariant,
                        ),
                        gradient: i == selected ? blueFill : null,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: Text(
                        items[i],
                        key: i == selected ? _selectedKey : null,
                        style: TextStyle(
                          fontSize: 13,
                          color: i == selected
                              ? Colors.white
                              : theme.colorScheme.onSurface,
                          fontWeight: i == selected
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
