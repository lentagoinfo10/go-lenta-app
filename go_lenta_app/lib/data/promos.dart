import 'package:flutter/material.dart';

/// Баннер акции. Тексты — ключи для L10n.
class Promo {
  const Promo({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.colors,
    this.image,
  });

  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;
  final List<Color> colors;
  final String? image;
}

const homePromos = <Promo>[
  Promo(
    title: 'Выпускной 2027',
    subtitle: 'Именные ленты и комбо для яркого финала',
    badge: '2027',
    icon: Icons.auto_awesome_rounded,
    colors: [Color(0xFF10285A), Color(0xFF1F4FA3)],
    image: 'assets/img/hero-golenta.webp',
  ),
  Promo(
    title: 'Скидки до 51%',
    subtitle: 'На комбо для выпускников 9–11 классов',
    badge: '-51%',
    icon: Icons.percent_rounded,
    colors: [Color(0xFF7B1238), Color(0xFFB0175B)],
    image: 'assets/img/hero-golenta-2.webp',
  ),
  Promo(
    title: 'Бесплатный макет',
    subtitle: 'Посмотрите дизайн до заказа',
    badge: '0 ₸',
    icon: Icons.brush_rounded,
    colors: [Color(0xFF0F7A5A), Color(0xFF14532D)],
    image: 'assets/img/hero-golenta-3.webp',
  ),
  Promo(
    title: 'Доставка по Казахстану',
    subtitle: 'Бесплатно к каждому заказу',
    badge: 'KZ',
    icon: Icons.local_shipping_rounded,
    colors: [Color(0xFF172A55), Color(0xFF0F172A)],
  ),
  Promo(
    title: 'Шарф-ленты',
    subtitle: 'Сатиновые и тканевые — на выбор',
    badge: 'NEW',
    icon: Icons.style_rounded,
    colors: [Color(0xFF6A2C91), Color(0xFF262A5C)],
  ),
];

const promoBanners = <Promo>[
  Promo(
    title: 'Подарки за объём',
    subtitle: 'От 15 штук — лента учителю',
    badge: 'GIFT',
    icon: Icons.card_giftcard_rounded,
    colors: [Color(0xFF10285A), Color(0xFF1F4FA3)],
  ),
  Promo(
    title: 'Стразы в подарок',
    subtitle: 'На всю надпись в PREMIUM',
    badge: 'PREMIUM',
    icon: Icons.auto_awesome_rounded,
    colors: [Color(0xFF6E1530), Color(0xFFB0175B)],
  ),
  Promo(
    title: 'Бесплатная доставка',
    subtitle: 'По всему Казахстану',
    badge: 'KZ',
    icon: Icons.local_shipping_rounded,
    colors: [Color(0xFF0F7A5A), Color(0xFF14532D)],
  ),
];
