import 'package:flutter/material.dart';

/// Баннер акции. Тексты — ключи для L10n.
class Promo {
  const Promo({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.colors,
    this.id = '',
    this.link,
    this.image,
  });

  final String id;
  final Map? link;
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
    colors: [Color(0xFF12101C), Color(0xFF102962)],
    image: 'assets/img/hero-golenta-2.webp',
  ),
  Promo(
    title: 'Бесплатный макет',
    subtitle: 'Посмотрите дизайн до заказа',
    badge: '0 ₸',
    icon: Icons.brush_rounded,
    colors: [Color(0xFF0D1018), Color(0xFF13377A)],
    image: 'assets/img/hero-golenta.webp',
  ),
  Promo(
    title: 'Доставка по Казахстану',
    subtitle: 'Бесплатно к каждому заказу',
    badge: 'KZ',
    icon: Icons.local_shipping_rounded,
    colors: [Color(0xFF0D1F4F), Color(0xFF1553E8)],
  ),
  Promo(
    title: 'Шарф-ленты',
    subtitle: 'Сатиновые и тканевые — на выбор',
    badge: 'Новинка',
    icon: Icons.style_rounded,
    colors: [Color(0xFF0D1018), Color(0xFF172E68)],
    image: 'assets/img/hero-golenta-3.webp',
  ),
];

const promoBanners = <Promo>[
  Promo(
    title: 'Подарки за объём',
    subtitle: 'От 15 штук — лента учителю',
    badge: 'Подарок',
    icon: Icons.card_giftcard_rounded,
    colors: [Color(0xFF0D1F4F), Color(0xFF1553E8)],
  ),
  Promo(
    title: 'Стразы в подарок',
    subtitle: 'На всю надпись в PREMIUM',
    badge: 'PREMIUM',
    icon: Icons.auto_awesome_rounded,
    colors: [Color(0xFF151629), Color(0xFF263F95)],
  ),
  Promo(
    title: 'Бесплатная доставка',
    subtitle: 'По всему Казахстану',
    badge: 'KZ',
    icon: Icons.local_shipping_rounded,
    colors: [Color(0xFF0A162F), Color(0xFF13489F)],
  ),
];
