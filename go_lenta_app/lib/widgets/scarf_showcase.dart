import 'package:flutter/material.dart';

import '../data/scarf.dart';
import 'ribbon_preview.dart';
import 'scarf_fabric.dart';

/// Show the whole 15:1 piece and two close-ups of that same artwork. The
/// binding for the PDF is on [overview] only, never on the studio surface.
class ScarfShowcase extends StatelessWidget {
  const ScarfShowcase({
    super.key,
    required this.design,
    required this.overview,
  });
  final RibbonDesign design;
  final Widget overview;

  static BoxDecoration surface(RibbonDesign design) => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: design.fill.color.computeLuminance() < .48
          ? const [Color(0xFFD7DEE7), Color(0xFFF6F7F9), Color(0xFFDBDFE6)]
          : const [Color(0xFF404753), Color(0xFF242931), Color(0xFF373E48)],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final darkFabric = design.fill.color.computeLuminance() < .48;
    return Align(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 510),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: DecoratedBox(
            decoration: surface(design),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 13,
                    horizontal: 10,
                  ),
                  child: CustomPaint(
                    painter: const ScarfShadow(),
                    child: overview,
                  ),
                ),
                ColoredBox(
                  color: darkFabric ? const Color(0x1F252A38) : Colors.white24,
                  child: const SizedBox(height: 1, width: double.infinity),
                ),
                const SizedBox(height: 12),
                _end(true),
                const SizedBox(height: 10),
                _end(false),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _end(bool left) {
    const viewWidth = scarfPrintInsetMm + scarfPrintLengthMm + 52;
    return Padding(
      padding: EdgeInsets.only(left: left ? 10 : 0, right: left ? 0 : 10),
      child: AspectRatio(
        aspectRatio: viewWidth / scarfWidthMm,
        child: ClipRect(
          clipper: _EdgeClip(left),
          child: FittedBox(
            fit: BoxFit.fitHeight,
            alignment: left ? Alignment.centerLeft : Alignment.centerRight,
            child: CustomPaint(
              painter: const ScarfShadow(),
              child: SizedBox(
                width: scarfLengthMm,
                height: scarfWidthMm,
                child: RibbonPreview(design: design),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Clip the inner end of a crop, leaving space for the shadow above and below.
class _EdgeClip extends CustomClipper<Rect> {
  const _EdgeClip(this.left);
  final bool left;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    left ? -10 : 0,
    -6,
    size.width + (left ? 0 : 10),
    size.height + 10,
  );

  @override
  bool shouldReclip(_EdgeClip oldClipper) => oldClipper.left != left;
}
