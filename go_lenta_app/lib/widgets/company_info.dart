import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/catalog.dart';
import '../l10n.dart';
import '../theme.dart';
import 'panel.dart';

class CompanyInfo extends StatelessWidget {
  const CompanyInfo({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          L10n.t(context, 'О компании GO LENTA'),
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          L10n.t(
            context,
            'Мы создаём именные выпускные ленты и комбо в Казахстане. '
            'Бесплатный макет, доставка по стране и подарки за объём.',
          ),
          style: theme.textTheme.bodyMedium!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        AppPanel(
          child: Column(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: AspectRatio(
                  aspectRatio: 1000 / 580.8,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: SvgPicture.asset(
                          'assets/img/kazakhstan.svg',
                          colorFilter: ColorFilter.mode(
                            theme.colorScheme.primary.withValues(alpha: .20),
                            BlendMode.srcIn,
                          ),
                          excludeFromSemantics: true,
                        ),
                      ),
                      const Align(
                        alignment: Alignment(.28, -.28),
                        child: _MapPin(label: 'Астана'),
                      ),
                      const Align(
                        alignment: Alignment(.65, .82),
                        child: _MapPin(label: 'Алматы'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                  final width = constraints.maxWidth / scale;
                  final columns = width >= 456
                      ? 4
                      : width >= 210
                      ? 2
                      : 1;
                  return Wrap(
                    runSpacing: 16,
                    children: [
                      for (final stat in stats.entries)
                        SizedBox(
                          width: constraints.maxWidth / columns,
                          child: Column(
                            children: [
                              Text(
                                L10n.t(context, stat.key),
                                style: theme.textTheme.titleLarge!.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                L10n.t(context, stat.value),
                                style: theme.textTheme.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: cobalt,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x4D1553E8),
                blurRadius: 8,
                spreadRadius: 3,
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          L10n.t(context, label),
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
