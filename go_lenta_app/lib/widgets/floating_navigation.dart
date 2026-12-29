import '../app_state.dart';
import 'package:flutter/material.dart';

import '../l10n.dart';
import '../theme.dart';

class FloatingNavigation extends StatelessWidget {
  const FloatingNavigation({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const _items = [
    (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Каталог'),
    (Icons.draw_outlined, Icons.draw_rounded, 'Дизайн'),
    (Icons.local_mall_outlined, Icons.local_mall_rounded, 'Аксессуары'),
    (Icons.forum_outlined, Icons.forum_rounded, 'Контакты'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                shadows: [
                  BoxShadow(
                    color: dark
                        ? const Color(0x80000000)
                        : const Color(0x20122D67),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: dark
                        ? colors.primary.withValues(alpha: .25)
                        : colors.outlineVariant,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Ink(
                  height: 58,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: dark
                          ? [colors.surfaceContainerLow, colors.surface]
                          : [colors.surface, theme.scaffoldBackgroundColor],
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final i in AppState.of(context).store.studio.nav)
                        Expanded(
                          child: _Destination(
                            index: i,
                            label: L10n.t(context, _items[i].$3),
                            icon: i == selectedIndex
                                ? _items[i].$2
                                : _items[i].$1,
                            selected: i == selectedIndex,
                            duration: duration,
                            onTap: () => onDestinationSelected(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Destination extends StatelessWidget {
  const _Destination({
    required this.index,
    required this.label,
    required this.icon,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final int index;
  final String label;
  final IconData icon;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    // The whole quarter of the capsule is tappable, including the space
    // outside the circular selection indicator.
    return Semantics(
      key: ValueKey('nav-$index'),
      label: label,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: selected ? 1.0 : 0.0),
              curve: Curves.easeOutCubic,
              duration: duration,
              builder: (context, progress, _) => Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: blueFill.scale(progress),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: .2 * progress),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: cobalt.withValues(alpha: .26 * progress),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  icon,
                  size: 25,
                  color: Color.lerp(muted, Colors.white, progress),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
