import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../l10n.dart';
import '../theme.dart';

/// Блок «О компании» с картой Казахстана и короткой информацией.
class CompanyInfo extends StatelessWidget {
  const CompanyInfo({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mapColor = isDark ? AppColors.goldLight : AppColors.navy;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            L10n.t(context, 'О компании GO LENTA'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            L10n.t(
              context,
              'Мы создаём именные выпускные ленты и комбо в Казахстане. '
              'Бесплатный макет, доставка по стране и подарки за объём.',
            ),
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              children: [
                AspectRatio(
                  aspectRatio: 1000 / 580.8,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: SvgPicture.asset(
                          'assets/img/kazakhstan.svg',
                          colorFilter: ColorFilter.mode(
                            mapColor.withValues(alpha: 0.14),
                            BlendMode.srcIn,
                          ),
                          fit: BoxFit.contain,
                        ),
                      ),
                      const Align(
                        alignment: Alignment(0.02, -0.28),
                        child: _MapPin(label: 'Астана'),
                      ),
                      const Align(
                        alignment: Alignment(0.55, 0.42),
                        child: _MapPin(label: 'Алматы'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: const [
                    Expanded(child: _CompanyStat(value: '6 лет', label: 'опыта')),
                    Expanded(child: _CompanyStat(value: '772 520+', label: 'лент сделано')),
                    Expanded(child: _CompanyStat(value: '27', label: 'городов')),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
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
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: AppColors.gold,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 6,
              ),
            ],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          L10n.t(context, label),
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: AppColors.muted,
          ),
        ),
      ],
    );
  }
}

class _CompanyStat extends StatelessWidget {
  const _CompanyStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.goldLight
                : AppColors.navy,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          L10n.t(context, label),
          style: const TextStyle(fontSize: 10, color: AppColors.muted),
        ),
      ],
    );
  }
}
