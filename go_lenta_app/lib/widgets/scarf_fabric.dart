import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/scarf.dart';

/// A single, unfolded STYLE stole, drawn at one logical unit per millimetre.
/// The paper and contact shadow are display-only and stay out of the export.
class ScarfFabric extends CustomPainter {
  const ScarfFabric(this.color, {this.miniature = false});

  final Color color;
  final bool miniature;

  static const _length = scarfLengthMm;
  static const _tip = scarfTasselMm;
  static const _shoulder = _tip + scarfPointMm;
  static final _cloth = Path()
    ..moveTo(_tip, 50)
    ..lineTo(_shoulder, 1)
    ..cubicTo(320, -1.5, 482, 3.8, 648, 1.1)
    ..cubicTo(915, -1.5, 1122, 3, _length - _shoulder, .8)
    ..lineTo(_length - _tip, 50)
    ..lineTo(_length - _shoulder, 99)
    ..cubicTo(1135, 101, 950, 97.1, 732, 99.1)
    ..cubicTo(507, 101, 346, 97.5, _shoulder, 99.4)
    ..close();

  // Cache the short, irregular stitch runs and fine diagonal twill. Keeping
  // them fixed means changing a letter never changes the surface texture.
  static final _hem = Path()
    ..moveTo(_tip + 4, 50)
    ..lineTo(_shoulder + 1.5, 4.2)
    ..cubicTo(320, 1.7, 482, 7, 648, 4.3)
    ..cubicTo(915, 1.7, 1122, 6.2, _length - _shoulder - 1.5, 4)
    ..lineTo(_length - _tip - 4, 50)
    ..lineTo(_length - _shoulder - 1.5, 95.8)
    ..cubicTo(1135, 97.8, 950, 93.9, 732, 95.9)
    ..cubicTo(507, 97.8, 346, 94.3, _shoulder + 1.5, 96.2)
    ..close();
  static final _stitches = _seam();
  static final _weave = _threads();

  static Path _seam() {
    final path = Path();
    final hem = _hem.computeMetrics().first;
    for (double d = 0; d < hem.length - 2; d += 2.7) {
      final a = hem.getTangentForOffset(d)!.position;
      final b = hem.getTangentForOffset(d + 1.75)!.position;
      path.moveTo(a.dx, a.dy);
      path.lineTo(b.dx, b.dy);
    }
    return path;
  }

  static List<Offset> _threads() {
    final random = math.Random(427);
    final points = <Offset>[];
    for (double x = _tip - 40; x < _length - _tip; x += .82) {
      final dx = x + random.nextDouble() * .25;
      points.add(Offset(dx, 0));
      points.add(Offset(dx + 37, scarfWidthMm));
    }
    for (double y = 0; y < scarfWidthMm; y += .71) {
      points.add(Offset(_tip, y));
      points.add(Offset(_length - _tip, y + .15));
    }
    return points;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipPath(_cloth);
    // Transverse satin sheen with a slightly rolled, darker lower edge.
    final base = Color.lerp(
      color,
      Colors.black,
      color.computeLuminance() < .22 ? .14 : .035,
    )!;
    final highlight = Color.lerp(base, Colors.white, .16)!;
    final deep = Color.lerp(base, Colors.black, .42)!;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          [
            deep,
            highlight,
            base,
            Color.lerp(base, highlight, .16)!,
            base,
            Color.lerp(base, deep, .30)!,
            base,
            deep,
          ],
          const [0, .016, .045, .21, .52, .90, .97, 1],
        ),
    );
    // Long, soft changes in the nap, with asymmetric creases at the neck.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(120, 15),
          const Offset(1370, 95),
          const [
            Color(0x22000000),
            Color(0x08FFFFFF),
            Color(0x00000000),
            Color(0x16000000),
            Color(0x04FFFFFF),
            Color(0x0A000000),
            Color(0x30000000),
            Color(0x12FFFFFF),
            Color(0x00000000),
            Color(0x24000000),
            Color(0x09FFFFFF),
            Color(0x09000000),
            Color(0x13000000),
            Color(0x04FFFFFF),
            Color(0x26000000),
          ],
          const [
            0,
            .08,
            .18,
            .29,
            .365,
            .425,
            .464,
            .487,
            .526,
            .56,
            .61,
            .71,
            .81,
            .90,
            1,
          ],
        ),
    );
    if (!miniature) {
      // Gentle highlights where the stitched ends lift from the surface.
      for (final (x, y, angle, length) in const [
        (127.0, 39.0, -.69, 84.0),
        (190.0, 100.0, -.13, 146.0),
        (590.0, 0.0, .08, 230.0),
        (802.0, 109.0, -.26, 171.0),
        (1301.0, 7.0, .08, 170.0),
        (1370.0, 65.0, .52, 79.0),
      ]) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(angle);
        canvas.scale(length, 19);
        canvas.drawCircle(
          Offset.zero,
          1,
          Paint()
            ..shader = ui.Gradient.radial(Offset.zero, 1, const [
              Color(0x19FFFFFF),
              Color(0x00FFFFFF),
            ]),
        );
        canvas.restore();
      }
      canvas.drawPoints(
        ui.PointMode.lines,
        _weave,
        Paint()
          ..strokeWidth = .23
          ..color = const Color(0x12000000),
      );
      final thread = Paint()..style = PaintingStyle.stroke;
      canvas.drawPath(
        _hem,
        thread
          ..strokeWidth = 1.2
          ..color = const Color(0x28000000),
      );
      canvas.drawPath(
        _stitches,
        thread
          ..strokeWidth = .56
          ..color = const Color(0x38FFFFFF),
      );
      canvas.drawPath(
        _cloth,
        thread
          ..strokeWidth = 1.3
          ..color = const Color(0x50000000),
      );
    }
    canvas.restore();
    _tassel(canvas, 9, 4);
    canvas.save();
    canvas.translate(size.width, 0);
    canvas.scale(-1, 1);
    _tassel(canvas, 43, -2.6);
    canvas.restore();
  }

  // A tied silk brush at the point, with a hanging loop, wound collar and
  // fine loose filaments. The two ends have different strand distributions.
  void _tassel(Canvas canvas, int seed, double drift) {
    final silver = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 29),
        const Offset(0, 72),
        const [
          Color(0xFF7E8087),
          Color(0xFFE7E7E8),
          Color(0xFFA7A6AD),
          Color(0xFFF8F8FB),
          Color(0xFFBCBDC6),
          Color(0xFF858693),
        ],
        const [0, .22, .4, .57, .72, 1],
      );
    final cord = Path()
      ..moveTo(85, 48)
      ..quadraticBezierTo(101, 43.7, 101.4, 50)
      ..quadraticBezierTo(100.2, 56.5, 85, 52);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      cord,
      stroke
        ..strokeWidth = 3.4
        ..color = const Color(0xFF888790),
    );
    canvas.drawPath(
      cord,
      stroke
        ..strokeWidth = 1.7
        ..color = const Color(0xFFE3E2E1),
    );
    final bundle = Path()
      ..moveTo(84, 46.5)
      ..cubicTo(55, 44.7, 32, 36.1 + drift, 5, 33 + drift)
      ..quadraticBezierTo(1.5, 49 + drift, 5.5, 68 + drift)
      ..cubicTo(37, 64 + drift, 62, 55.5, 84, 54)
      ..close();
    canvas.drawPath(bundle, silver);
    final rand = math.Random(seed);
    final strands = miniature ? 18 : 165;
    const silk = [
      Color(0xE4FFFFFF),
      Color(0xAB777887),
      Color(0xD5E1E2EA),
      Color(0xD1A7A9B4),
      Color(0xD8F4F4F6),
      Color(0x946B6A76),
    ];
    for (int i = 0; i < strands; i++) {
      final t = rand.nextDouble() * 2 - 1;
      final wave = 1.7 * math.sin(8 * t + seed);
      final start = 50 + t * 3.8;
      final end =
          50 +
          drift +
          t * 20.8 +
          rand.nextDouble() * 1.8 +
          (i % 12 == 0 ? t * 4.8 : 0);
      final path = Path()
        ..moveTo(84, start)
        ..cubicTo(
          60,
          start + 4 * t + wave - drift * .45,
          29,
          end - 5 * t + wave + drift * .8,
          1 + rand.nextDouble() * 6 + t * t * 1.5,
          end,
        );
      canvas.drawPath(
        path,
        stroke
          ..color = silk[rand.nextInt(silk.length)]
          ..strokeWidth = .26 + rand.nextDouble() * .62,
      );
    }
    silver.shader = ui.Gradient.linear(
      const Offset(0, 44),
      const Offset(0, 56),
      const [
        Color(0xFF676671),
        Color(0xFFFFFFFF),
        Color(0xFFBCBBC3),
        Color(0xFFF1F0F4),
        Color(0xFF686777),
      ],
      const [0, .25, .44, .64, 1],
    );
    canvas.drawOval(const Rect.fromLTWH(84, 44.2, 10.4, 11.6), silver);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(77, 45, 10, 10),
        const Radius.circular(2),
      ),
      silver,
    );
    for (double x = 78; x < 87; x += 1.6) {
      canvas.drawLine(
        Offset(x, 45),
        Offset(x - .45, 55),
        stroke
          ..strokeWidth = .48
          ..color = const Color(0x74000000),
      );
    }
  }

  @override
  bool shouldRepaint(ScarfFabric oldDelegate) =>
      color != oldDelegate.color || miniature != oldDelegate.miniature;
}

/// Soft contact shadow on the display surface, outside the print boundary.
class ScarfShadow extends CustomPainter {
  const ScarfShadow();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / scarfLengthMm, size.height / scarfWidthMm);
    final paint = Paint()
      ..color = const Color(0x540D0F1E)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.translate(1, 5);
    canvas.drawPath(ScarfFabric._cloth, paint);
    for (final x in [0.0, scarfLengthMm - scarfTasselMm]) {
      canvas.drawOval(Rect.fromLTWH(x, 39, scarfTasselMm, 23), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ScarfShadow oldDelegate) => false;
}
