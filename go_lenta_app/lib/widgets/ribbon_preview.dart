import 'store_image.dart';
import '../data/studio.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/designer.dart';
import '../data/scarf.dart';
import 'scarf_fabric.dart';

enum RibbonKind {
  flat('Плоская лента'),
  scarf('Шарф-лента');

  const RibbonKind(this.label);
  final String label;
}

/// Artwork dimensions are expressed in millimetres for display and PDF.
class RibbonDesign {
  const RibbonDesign({
    this.custom = const {},
    this.kind = RibbonKind.flat,
    this.mainText = 'Jas tulek 2027',
    this.name = 'Armankyzy Alua',
    this.school = '',
    this.klass = '11 «А»',
    this.klass2 = 'КЛАСС',
    this.fillIndex = 9,
    this.fontIndex = 0,
    this.inkIndex = 1,
    this.ornLeft = 'e7',
    this.ornRight = 'r_feather',
    this.flourish = '',
    this.border = 'lines',
  });

  final Map<int, Map> custom;
  int get surcharge =>
      custom.values.fold<int>(0, (n, r) => n + (r['extra'] as int));
  final RibbonKind kind;
  final String mainText;
  final String name;
  final String school;
  final String klass;
  final String klass2;
  final int fillIndex;
  final int fontIndex;
  final int inkIndex;
  final String ornLeft;
  final String ornRight;
  final String flourish;
  final String border;

  Size get previewSize => switch (kind) {
    RibbonKind.flat => const Size(900, 100),
    RibbonKind.scarf => const Size(scarfLengthMm, scarfWidthMm),
  };

  RibbonColor get fill {
    final r = custom.values
        .where((v) => ['Түс', 'Мата'].contains(v['kind']))
        .lastOrNull;
    return r == null
        ? ribbonColors[fillIndex]
        : RibbonColor(
            0,
            r['name'],
            Studio.color(r['color']) ?? ribbonColors[fillIndex].color,
          );
  }

  RibbonFont get font {
    final r = custom.values.where((v) => v['kind'] == 'Шрифт').firstOrNull;
    return r == null
        ? ribbonFonts[fontIndex]
        : ribbonFonts
                  .where((f) => f.name == r['value'] || f.family == r['value'])
                  .firstOrNull ??
              RibbonFont(
                r['name'],
                (r['font'] ?? '') != '' ? r['font'] : r['value'],
              );
  }

  InkColor get ink {
    final r = custom.values.where((v) => v['kind'] == 'Жазу түсі').firstOrNull;
    return r == null
        ? inkColors[inkIndex]
        : InkColor(
            'custom',
            r['name'],
            Studio.color(r['color']) ?? inkColors[inkIndex].color,
          );
  }

  RibbonDesign copyWith({
    Map<int, Map>? custom,
    RibbonKind? kind,
    String? mainText,
    String? name,
    String? school,
    String? klass,
    String? klass2,
    int? fillIndex,
    int? fontIndex,
    int? inkIndex,
    String? ornLeft,
    String? ornRight,
    String? flourish,
    String? border,
  }) {
    return RibbonDesign(
      custom: custom ?? this.custom,
      kind: kind ?? this.kind,
      mainText: mainText ?? this.mainText,
      name: name ?? this.name,
      school: school ?? this.school,
      klass: klass ?? this.klass,
      klass2: klass2 ?? this.klass2,
      fillIndex: fillIndex ?? this.fillIndex,
      fontIndex: fontIndex ?? this.fontIndex,
      inkIndex: inkIndex ?? this.inkIndex,
      ornLeft: ornLeft ?? this.ornLeft,
      ornRight: ornRight ?? this.ornRight,
      flourish: flourish ?? this.flourish,
      border: border ?? this.border,
    );
  }

  /// Keep edits in the editor, but never print or send an inactive slot.
  RibbonDesign get visible {
    final ornament = ornamentByKey(ornLeft);
    return copyWith(
      klass: ornament.slots.any((slot) => !slot.names) ? klass : '',
      klass2: ornament.hasNameSlot ? klass2 : '',
    );
  }

  bool get usesFontFallback => switch (font.family) {
    'Parisienne' ||
    'Sacramento' ||
    'AlexBrush' => RegExp(r'[\u0400-\u04FF]').hasMatch(mainText),
    'MarckScript' ||
    'GreatVibes' => RegExp('[ӘәҒғҚқҢңӨөҰұҮүҺһ]').hasMatch(mainText),
    _ => false,
  };

  TextStyle get lettering => TextStyle(
    fontFamily: font.family,
    fontFamilyFallback: const ['BadScript', 'PdfSans'],
    height: 1.0,
  );

  String get summary => summaryFor((s) => s);

  String summaryFor(String Function(String) t) =>
      detailsFor(t).map((row) => '${row.$1}: ${row.$2}').join('\n');

  List<(String, String)> detailsFor(String Function(String) t) {
    final rendered = visible;
    final flourishLabel = flourishes.firstWhere((f) => f.key == flourish).label;
    final borderLabel = borderStyles.firstWhere((b) => b.key == border).label;
    return [
      (t('Тип ленты'), t(kind.label)),
      if (kind == RibbonKind.scarf) ...[
        (t('Размер шарфа'), scarfSize),
        (t('Область печати'), t(scarfPrint)),
      ],
      (t('Цвет ленты'), '№${fill.number} ${t(fill.name)}'),
      (t('Шрифт'), font.name),
      (t('Цвет надписи'), t(ink.name)),
      (t('Узор слева'), t(ornamentByKey(ornLeft).label)),
      (t('Узор справа'), t(ornamentByKey(ornRight).label)),
      (t('Внешний узор'), t(flourishLabel)),
      (t('Кайма'), t(borderLabel)),
      if (mainText.trim().isNotEmpty)
        (
          t(kind == RibbonKind.scarf ? 'Надпись слева' : 'Главная надпись'),
          mainText,
        ),
      if (name.trim().isNotEmpty)
        (t(kind == RibbonKind.scarf ? 'Имя справа' : 'Имя на ленте'), name),
      if (school.trim().isNotEmpty)
        (
          t(kind == RibbonKind.scarf ? 'Школа справа' : 'Школа на ленте'),
          school,
        ),
      if (rendered.klass.trim().isNotEmpty) (t('Класс в узоре'), klass),
      if (rendered.klass2.trim().isNotEmpty) (t('Надпись на ленточке'), klass2),
    ];
  }

  /// Значения для полей формы на сайте go-lenta.kz.
  Map<String, String> get fields => {
    'd_preset': '',
    'd_fill': fill.color.toARGB32().toRadixString(16).padLeft(8, '0'),
    'd_tcolor': ink.key,
    'd_font': 'f${fontIndex + 1}',
    'd_orn_l': ornLeft,
    'd_orn_r': ornRight,
    'd_flourish': flourish,
    'd_border': border,
    'd_text': mainText,
    'd_name': name,
    'd_bottom': school,
    'd_klass': visible.klass,
    'd_klass2': visible.klass2,
  };
}

class _Layout {
  const _Layout(this.top, this.bottom, this.nameY, this.bottomY);
  final double top;
  final double bottom;
  final double nameY;
  final double bottomY;
}

const _lineLayout = _Layout(10.5, 89.5, 20, 86.5);
const _ornLayout = _Layout(19, 81, 19, 91);
const _freeLayout = _Layout(5, 95, 19, 92);

/// Both previews share the editor's typography, palette and ornaments.
class RibbonPreview extends StatelessWidget {
  const RibbonPreview({
    super.key,
    required this.design,
    this.width,
    this.miniature = false,
  });
  final bool miniature;

  final RibbonDesign design;
  final double? width;

  static const _leftCenter = 175.0;
  static const _leftMax = 180.0;
  static const _rightCenter = 760.0;
  static const _rightMax = 150.0;
  static const _textCenter = 470.0;
  static const _textMax = 380.0;

  _Layout get _layout => switch (design.border) {
    'lines' => _lineLayout,
    'orn' => _ornLayout,
    _ => _freeLayout,
  };

  @override
  Widget build(BuildContext context) {
    final photos = design.custom.values.where((r) => r['image'] != '');
    if (photos.isEmpty) return artwork();
    return Stack(
      children: [
        artwork(),
        for (final r in photos)
          Positioned.fill(
            child: Align(
              alignment: Alignment(
                r['position'] == 'Сол жақ'
                    ? -.72
                    : r['position'] == 'Оң жақ'
                    ? 0.72
                    : 0,
                0,
              ),
              child: FractionallySizedBox(
                heightFactor: .68,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: StoreImage(r['image'], fit: BoxFit.contain),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget artwork() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = width ?? constraints.maxWidth;
        if (design.kind == RibbonKind.scarf) return _scarf(w);
        final s = w / design.previewSize.width;
        final bandWidth = 900 * s;
        final layout = _layout;
        final fill = design.fill.color;
        final ink = design.ink.color;

        final children = <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.lerp(fill, Colors.white, 0.10)!,
                    fill,
                    Color.lerp(fill, Colors.black, 0.10)!,
                  ],
                  stops: const [0, 0.45, 1],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.center,
                    colors: [
                      Colors.white.withValues(alpha: 0.22),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ];

        children.addAll(_border(ink, s));
        children.addAll(
          _ornament(
            key: design.ornLeft,
            center: _leftCenter,
            maxWidth: _leftMax,
            layout: layout,
            ink: ink,
            s: s,
            klass: design.klass,
            klass2: design.klass2,
          ),
        );
        children.addAll(
          _ornament(
            key: design.ornRight,
            center: _rightCenter,
            maxWidth: _rightMax,
            layout: layout,
            ink: ink,
            s: s,
            klass: '',
            klass2: '',
          ),
        );
        children.addAll(_flourish(ink, layout, s));
        children.addAll(_texts(layout, ink, s));

        final content = Stack(clipBehavior: Clip.hardEdge, children: children);
        return SizedBox(
          width: bandWidth,
          height: 100 * s,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2 * s.clamp(0.4, 2)),
            child: content,
          ),
        );
      },
    );
  }

  Widget _scarf(double width) {
    final ink = design.ink.color;
    const endCenter = scarfTasselMm + scarfPointMm + 40;
    const leftEdge = scarfPrintInsetMm;
    const rightEdge = scarfLengthMm - scarfPrintInsetMm - scarfPrintLengthMm;
    final right = design.name.trim().isEmpty ? design.school : design.name;
    final second = design.name.trim().isEmpty ? '' : design.school;
    final layout = _layout;
    return SizedBox(
      width: width,
      height: width / design.previewSize.aspectRatio,
      child: FittedBox(
        child: SizedBox(
          width: scarfLengthMm,
          height: scarfWidthMm,
          child: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: ScarfFabric(
                      design.fill.color,
                      miniature: miniature,
                    ),
                  ),
                ),
              ),
              ..._scarfTrim(ink),
              ..._ornament(
                key: design.ornLeft,
                center: endCenter,
                maxWidth: 70,
                layout: layout,
                ink: ink,
                s: 1,
                klass: design.klass,
                klass2: design.klass2,
              ),
              ..._ornament(
                key: design.ornRight,
                center: scarfLengthMm - endCenter,
                maxWidth: 70,
                layout: layout,
                ink: ink,
                s: 1,
                klass: '',
                klass2: '',
              ),
              _scarfPrint(
                'scarf-left-print',
                leftEdge,
                layout,
                design.mainText,
              ),
              _scarfPrint(
                'scarf-right-print',
                rightEdge,
                layout,
                right,
                second,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Both text boxes are measured on the actual scarf, independently of screen
  // scale. Long names shrink inside the print area and cannot cross the centre.
  Widget _scarfPrint(
    String id,
    double start,
    _Layout layout,
    String title, [
    String subtitle = '',
  ]) {
    final ink = design.ink.color;
    Widget lettering(String value, TextStyle style, {bool secondary = false}) {
      final text = value.trim();
      if (text.isEmpty) return const SizedBox.shrink();
      final font = style.copyWith(
        inherit: false,
        color: ink,
        fontSize: 52,
        height: 1.24,
      );
      final metrics = TextPainter(
        text: TextSpan(text: text, style: font),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final ratio = metrics.width / metrics.height;
      metrics.dispose();
      if (!ratio.isFinite || ratio <= 0) return const SizedBox.shrink();
      // Leave 8 mm at each edge for the swashes of italic capitals.
      // Limit optical expansion for initials and short words.
      return LayoutBuilder(
        builder: (context, box) {
          final maxWidth = box.maxWidth - 16;
          final width = math.min(
            maxWidth,
            box.maxHeight * ratio * (secondary ? 1 : 1.45),
          );
          final height = math.min(box.maxHeight, width / ratio);
          return Center(
            child: SizedBox(
              width: width,
              height: height,
              child: FittedBox(
                fit: BoxFit.fill,
                child: _inkText(text, ink, font),
              ),
            ),
          );
        },
      );
    }

    return Positioned(
      left: start,
      top: layout.top,
      width: scarfPrintLengthMm,
      height: layout.bottom - layout.top,
      child: ClipRect(
        key: ValueKey(id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 3, child: lettering(title, design.lettering)),
            if (subtitle.trim().isNotEmpty)
              Expanded(
                child: lettering(
                  subtitle,
                  const TextStyle(
                    fontFamily: 'PdfSans',
                    fontWeight: FontWeight.w700,
                  ),
                  secondary: true,
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _scarfTrim(Color ink) {
    final flourish = flourishes.firstWhere((f) => f.key == design.flourish);
    const start = scarfTasselMm + scarfPointMm + 8;
    const extent = scarfPrintInsetMm + scarfPrintLengthMm - start;
    final filter = ColorFilter.mode(ink, BlendMode.srcIn);
    return [
      // Keep the neck free of printing, even for the double-line border.
      for (final left in [true, false]) ...[
        if (design.border == 'lines')
          for (final y in const [6.5, 9.0, 90.1, 92.6])
            Positioned(
              left: left ? start : scarfLengthMm - start - extent,
              top: y,
              width: extent,
              height: y == 6.5 || y == 92.6 ? 1.25 : .7,
              child: ColoredBox(color: ink.withValues(alpha: .85)),
            ),
        if (design.border == 'orn')
          for (final y in const [4.0, 81.0])
            Positioned(
              left: left ? start : scarfLengthMm - start - extent,
              top: y,
              width: extent,
              height: 15,
              child: SvgPicture.asset(
                'assets/orn/orn-border_orn.svg',
                colorFilter: filter,
                fit: BoxFit.fill,
              ),
            ),
        if (flourish.key.isNotEmpty)
          Positioned(
            left: left ? scarfPrintInsetMm + scarfPrintLengthMm + 12 : null,
            right: left ? null : scarfPrintInsetMm + scarfPrintLengthMm + 12,
            top: 30,
            width: 70,
            height: 40,
            child: SvgPicture.asset(
              'assets/orn/orn-fl_${flourish.key}_${left ? 'r' : 'l'}.svg',
              colorFilter: filter,
              fit: BoxFit.contain,
            ),
          ),
      ],
    ];
  }

  List<Widget> _border(Color ink, double s) {
    if (design.border == 'lines') {
      const rows = [
        [4.0, 2.3],
        [7.7, 1.3],
        [91.0, 1.3],
        [93.7, 2.3],
      ];
      return [
        for (final row in rows)
          Positioned(
            left: 10 * s,
            top: row[0] * s,
            width: 880 * s,
            height: row[1] * s,
            child: ColoredBox(color: ink),
          ),
      ];
    }
    if (design.border == 'orn') {
      const w = 295.7;
      const h = 15.87;
      final xs = [12.0, 888 - w];
      return [
        for (final y in [2.6, 100 - 2.6 - h])
          for (final x in xs)
            Positioned(
              left: x * s,
              top: y * s,
              width: w * s,
              height: h * s,
              child: SvgPicture.asset(
                'assets/orn/orn-border_orn.svg',
                colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
                fit: BoxFit.fill,
              ),
            ),
      ];
    }
    return const [];
  }

  List<Widget> _ornament({
    required String key,
    required double center,
    required double maxWidth,
    required _Layout layout,
    required Color ink,
    required double s,
    required String klass,
    required String klass2,
  }) {
    if (key.isEmpty) return const [];
    final o = ornamentByKey(key);
    final boxH = layout.bottom - layout.top;
    final scale = math.min(maxWidth / o.width, boxH / o.height);
    final w = o.width * scale;
    final h = o.height * scale;
    final mid = (layout.top + layout.bottom) / 2;
    final x0 = center - w / 2;
    final y0 = mid - h / 2;

    final out = <Widget>[
      Positioned(
        left: x0 * s,
        top: y0 * s,
        width: w * s,
        height: h * s,
        child: SvgPicture.asset(
          'assets/orn/orn-$key.svg',
          colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
          fit: BoxFit.fill,
        ),
      ),
    ];

    for (final slot in o.slots) {
      final text = slot.names ? klass2 : klass;
      if (text.trim().isEmpty) continue;
      var size = slot.size * scale;
      final style = TextStyle(
        inherit: false,
        color: ink,
        fontSize: size,
        fontFamily: design.kind == RibbonKind.scarf ? 'PdfSans' : 'serif',
        fontWeight: slot.bold ? FontWeight.w700 : FontWeight.w600,
        fontStyle: FontStyle.italic,
        height: 1.1,
      );
      final textWidth = TextPainter.computeWidth(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      );
      final maxW = slot.maxWidth * scale;
      if (textWidth > maxW) size *= maxW / textWidth;
      out.add(
        Positioned(
          left: (x0 + slot.x * scale) * s,
          top: (y0 + slot.y * scale) * s,
          child: FractionalTranslation(
            translation: const Offset(-0.5, -0.72),
            child: Transform.rotate(
              angle: slot.rotated ? -math.pi / 2 : 0,
              child: _inkText(text, ink, style.copyWith(fontSize: size * s)),
            ),
          ),
        ),
      );
    }
    return out;
  }

  List<Widget> _flourish(Color ink, _Layout layout, double s) {
    if (design.flourish.isEmpty) return const [];
    final f = flourishes.firstWhere((f) => f.key == design.flourish);
    final flH = design.flourish == 'big' ? 24.0 : 11.0;
    final flW = f.width * flH / f.height;
    final mid = (layout.top + layout.bottom) / 2;
    final y = (mid - flH / 2) * s;
    final h = flH * s;
    return [
      Positioned(
        left: 11 * s,
        top: y,
        width: flW * s,
        height: h,
        child: SvgPicture.asset(
          'assets/orn/orn-fl_${f.key}_l.svg',
          colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
          fit: BoxFit.fill,
        ),
      ),
      Positioned(
        left: (900 - 11 - flW) * s,
        top: y,
        width: flW * s,
        height: h,
        child: SvgPicture.asset(
          'assets/orn/orn-fl_${f.key}_r.svg',
          colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
          fit: BoxFit.fill,
        ),
      ),
    ];
  }

  Widget _inkText(String text, Color ink, TextStyle style) {
    // The printed design has physical dimensions independent of UI settings.
    final child = Text(
      text,
      textAlign: TextAlign.center,
      textScaler: TextScaler.noScaling,
      maxLines: 1,
      softWrap: false,
      style: style,
    );
    if (design.inkIndex == 0) return child;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (rect) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(ink, Colors.white, 0.45)!,
          ink,
          Color.lerp(ink, Colors.white, 0.30)!,
          Color.lerp(ink, Colors.black, 0.15)!,
        ],
        stops: const [0, 0.35, 0.7, 1],
      ).createShader(rect),
      child: child,
    );
  }

  Widget _fit({
    required String text,
    required double center,
    required double baseline,
    required double size,
    required double maxWidth,
    required Color ink,
    required double s,
    TextStyle style = const TextStyle(),
  }) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    final base = style.copyWith(inherit: false, fontSize: size, color: ink);
    var painter = TextPainter(
      text: TextSpan(text: text, style: base),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    var finalStyle = base;
    if (painter.width > maxWidth && painter.width > 0) {
      finalStyle = base.copyWith(fontSize: size * maxWidth / painter.width);
      painter.dispose();
      painter = TextPainter(
        text: TextSpan(text: text, style: finalStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
    }
    final ascent = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    painter.dispose();
    final scaled = finalStyle.copyWith(fontSize: finalStyle.fontSize! * s);
    return Positioned(
      left: (center - maxWidth / 2) * s,
      top: (baseline - ascent) * s,
      width: maxWidth * s,
      child: _inkText(text, ink, scaled),
    );
  }

  List<Widget> _texts(_Layout layout, Color ink, double s) {
    final hasName = design.name.trim().isNotEmpty;
    final hasSchool = design.school.trim().isNotEmpty;
    final len = math.max(1, design.mainText.length);
    var size = len <= 12
        ? 44.0
        : len <= 16
        ? 38.0
        : len <= 20
        ? 32.0
        : len <= 26
        ? 26.0
        : 21.0;
    size = size.clamp(14.0, 44.0);
    final yMain =
        50 +
        size * 0.32 +
        (hasName && !hasSchool ? 6 : (!hasName && hasSchool ? -6 : 0));

    return [
      _fit(
        text: design.mainText,
        center: _textCenter,
        baseline: yMain,
        size: size,
        maxWidth: _textMax,
        ink: ink,
        s: s,
        style: design.lettering,
      ),
      _fit(
        text: design.name,
        center: _textCenter,
        baseline: layout.nameY,
        size: 14,
        maxWidth: _textMax,
        ink: ink,
        s: s,
        style: const TextStyle(
          fontFamily: 'serif',
          fontWeight: FontWeight.w700,
          fontStyle: FontStyle.italic,
        ),
      ),
      _fit(
        text: design.school,
        center: _textCenter,
        baseline: layout.bottomY,
        size: 12.5,
        maxWidth: _textMax,
        ink: ink,
        s: s,
        style: const TextStyle(
          fontFamily: 'serif',
          fontWeight: FontWeight.w700,
          fontStyle: FontStyle.italic,
        ),
      ),
    ];
  }
}
