import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Ink while it is still wet: bluer and shinier than when it has dried.
Color wetInk(Palette p) =>
    p.isDark ? const Color(0xFF8FB4FF) : const Color(0xFF2B55E0);

/// The shape of the place to sign, so that a signature fits wherever it is
/// shown again.
const signatureRatio = 2.15;

/// A signature. At [dry] 0 the ink is wet; it dries in the order it was
/// written, and at 1 it is as dark as the rest of the letter.
class Signature extends StatelessWidget {
  const Signature(this.strokes, {super.key, this.dry = 1, this.width = 3.4});

  final List<PenStroke> strokes;
  final double dry;
  final double width;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return AspectRatio(
      aspectRatio: signatureRatio,
      child: CustomPaint(
        painter: dry >= 1
            ? null
            : PenPainter(strokes, color: wetInk(p), width: width + .5),
        foregroundPainter: PenPainter(
          strokes,
          color: p.ink,
          width: width,
          progress: dry,
        ),
        child: dry >= 1
            ? null
            : Opacity(
                opacity: (1 - dry) * .75,
                child: CustomPaint(
                  // The light catching the wet ink.
                  painter: PenPainter(
                    strokes,
                    color: Colors.white,
                    width: width * .28,
                  ),
                ),
              ),
      ),
    );
  }
}
