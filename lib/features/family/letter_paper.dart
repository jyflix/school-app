import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'family_bits.dart';
import 'ticket_shape.dart';

/// A sheet of writing paper with a striped airmail edge. Requests, slips and
/// their answers are all written on it.
class LetterPaper extends StatelessWidget {
  const LetterPaper({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 26, 20, 20),
    this.striped = true,
  });

  final Widget child;
  final EdgeInsets padding;

  /// Off for paper that never went through the post.
  final bool striped;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return CustomPaint(
      painter: _PaperPainter(
        paper: paperOf(p),
        edge: paperEdge(p),
        stripes: striped ? (p.hill, p.hillShade) : null,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter({
    required this.paper,
    required this.edge,
    required this.stripes,
  });

  final Color paper;
  final Color edge;
  final (Color, Color)? stripes;

  static const _band = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(Corners.tile),
    );
    canvas.drawRRect(sheet, Paint()..color = paper);
    if (stripes case (final a, final b)?) {
      canvas
        ..save()
        ..clipRRect(sheet)
        ..clipRect(Rect.fromLTWH(0, 0, size.width, _band));
      const step = 17.0;
      var odd = false;
      for (var x = -_band; x < size.width + _band; x += step) {
        canvas.drawPath(
          Path()
            ..moveTo(x + _band, 0)
            ..lineTo(x + _band + 9, 0)
            ..lineTo(x + 9, _band)
            ..lineTo(x, _band)
            ..close(),
          Paint()..color = odd ? a : b,
        );
        odd = !odd;
      }
      canvas.restore();
    }
    canvas.drawRRect(
      sheet.deflate(.5),
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_PaperPainter old) =>
      old.paper != paper || old.edge != edge || old.stripes != stripes;
}

/// The dashed box on a form where a stamp will go.
class StampBox extends StatelessWidget {
  const StampBox(this.text, {super.key});

  /// What the box is waiting for.
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return CustomPaint(
      painter: DashedBox(p.ink.withValues(alpha: .34)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Symbols.hourglass_empty_rounded, size: 18, color: p.inkSoft),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: context.type.small.copyWith(color: p.inkSoft),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
