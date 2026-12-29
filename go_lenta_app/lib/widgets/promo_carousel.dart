import 'studio_widgets.dart';
import '../services/mobile_sync.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../data/promos.dart';
import '../l10n.dart';
import '../theme.dart';
import 'panel.dart';
import 'store_image.dart';

class PromoCarousel extends StatefulWidget {
  const PromoCarousel({
    super.key,
    required this.promos,
    this.height = 148,
    this.allowSwipe = true,
    this.firstSlide,
  });

  final List<Promo> promos;
  final double height;
  final bool allowSwipe;

  /// The catalog cover takes the place of the introductory campaign.
  final Widget? firstSlide;

  @override
  State<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<PromoCarousel>
    with WidgetsBindingObserver {
  final _controller = PageController(keepPage: false);
  Timer? _timer;
  int _page = 0;
  bool _autoPlay = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _autoPlay =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context) &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _schedule();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    final state = WidgetsBinding.instance.lifecycleState;
    if (!_autoPlay ||
        widget.promos.length < 2 ||
        (state != null && state != AppLifecycleState.resumed)) {
      return;
    }
    _timer = Timer(const Duration(seconds: 4), () {
      if (!_controller.hasClients ||
          _controller.position.isScrollingNotifier.value) {
        return;
      }
      if (_page + 1 == widget.promos.length) {
        _controller.jumpToPage(0);
      } else {
        _controller.nextPage(
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.promos.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final hero = widget.firstSlide != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: widget.height * (scale > 1 ? scale : 1.0),
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollStartNotification) _timer?.cancel();
              if (notification is ScrollEndNotification) _schedule();
              return false;
            },
            child: PageView.builder(
              controller: _controller,
              allowImplicitScrolling: MediaQuery.accessibleNavigationOf(
                context,
              ),
              physics: widget.allowSwipe
                  ? const PageScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              itemCount: widget.promos.length,
              onPageChanged: (value) => setState(() => _page = value),
              itemBuilder: (context, index) {
                if (hero && index == 0) return widget.firstSlide!;
                return Padding(
                  padding: hero
                      ? const EdgeInsets.symmetric(horizontal: 16, vertical: 6)
                      : EdgeInsets.zero,
                  child: GestureDetector(
                    onTap: () {
                      final p = widget.promos[index];
                      MobileSync.instance.activity(banner: p.id);
                      if (p.link != null) follow(context, p.link!);
                    },
                    child: _PromoCard(promo: widget.promos[index], hero: hero),
                  ),
                );
              },
            ),
          ),
        ),
        if (widget.promos.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.promos.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _page ? scheme.primary : scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _PromoCard extends StatelessWidget {
  const _PromoCard({required this.promo, required this.hero});

  final Promo promo;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 17;
    final photo = promo.image;
    return AppPanel(
      radius: hero ? 24 : 22,
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: promo.colors,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (photo != null) ...[
              Align(
                alignment: Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: .54,
                  heightFactor: 1,
                  child: StoreImage(
                    photo,
                    cacheWidth: 800,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -.28),
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      promo.colors.first,
                      promo.colors.first,
                      promo.colors.first.withValues(
                        alpha: largeText ? .8 : .03,
                      ),
                    ],
                    stops: const [0, .46, .71],
                  ),
                ),
              ),
            ] else
              Positioned(
                right: -12,
                bottom: -12,
                child: Transform.rotate(
                  angle: -.15,
                  child: Icon(
                    promo.icon,
                    size: hero ? 156 : 116,
                    color: Colors.white.withValues(alpha: .14),
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: photo != null && !largeText ? .62 : 1,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    12,
                    photo == null ? 18 : 6,
                    12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      DecoratedBox(
                        decoration: const ShapeDecoration(
                          gradient: blueFill,
                          shape: StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(promo.icon, size: 15, color: Colors.white),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  L10n.t(context, promo.badge),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    height: 1.25,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: hero ? 16 : 10),
                      Text(
                        L10n.t(context, promo.title),
                        maxLines: hero ? 3 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge!.copyWith(
                          color: Colors.white,
                          fontSize: hero ? 24 : 20,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Flexible(
                        child: Text(
                          L10n.t(context, promo.subtitle),
                          overflow: TextOverflow.ellipsis,
                          maxLines: hero ? 4 : 2,
                          style: const TextStyle(
                            color: Color(0xFFE3E8F6),
                            fontSize: 14,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
