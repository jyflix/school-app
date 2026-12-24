import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Half of a perforated ticket. The holes along the seam are cut half from the
/// body and half from the stub, so the edges look torn once they part.
class TicketHalf extends CustomClipper<Path> {
  const TicketHalf({required this.seamOnTop});

  final bool seamOnTop;

  static const _notch = 10.0;
  static const _hole = 2.3;
  static const _gap = 11.0;

  @override
  Path getClip(Size size) {
    const outer = Radius.circular(Corners.panel);
    final seam = seamOnTop ? 0.0 : size.height;
    final card = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          Offset.zero & size,
          topLeft: seamOnTop ? Radius.zero : outer,
          topRight: seamOnTop ? Radius.zero : outer,
          bottomLeft: seamOnTop ? outer : Radius.zero,
          bottomRight: seamOnTop ? outer : Radius.zero,
        ),
      );
    final cuts = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, seam), radius: _notch))
      ..addOval(
        Rect.fromCircle(center: Offset(size.width, seam), radius: _notch),
      );
    const inset = _notch + 9;
    final room = size.width - inset * 2;
    if (room > _gap) {
      final n = (room / _gap).floor();
      for (var i = 0; i <= n; i++) {
        cuts.addOval(
          Rect.fromCircle(
            center: Offset(inset + room * i / n, seam),
            radius: _hole,
          ),
        );
      }
    }
    return Path.combine(PathOperation.difference, card, cuts);
  }

  @override
  bool shouldReclip(TicketHalf old) => old.seamOnTop != seamOnTop;
}

/// The cut edge of a ticket half, so pale paper shows up on a pale page.
class TicketEdge extends CustomPainter {
  const TicketEdge(this.color, {required this.seamOnTop});

  final Color color;
  final bool seamOnTop;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    TicketHalf(seamOnTop: seamOnTop).getClip(size),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2,
  );

  @override
  bool shouldRepaint(TicketEdge old) =>
      old.color != color || old.seamOnTop != seamOnTop;
}

/// A low hill across the foot of a ticket.
class TicketGround extends CustomPainter {
  const TicketGround(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(0, size.height * .8)
      ..cubicTo(
        size.width * .3,
        size.height * .56,
        size.width * .62,
        size.height * .56,
        size.width,
        size.height * .74,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(TicketGround old) => old.color != color;
}

/// A line of ink drawn right through something that no longer counts, from the
/// bottom corner to the top.
class StrikeLine extends CustomPainter {
  const StrikeLine(this.t, this.color);

  /// How much of the line is drawn, 0 to 1.
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(w * .05, h * .93)
      ..cubicTo(w * .36, h * .66, w * .58, h * .52, w * .95, h * .08);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * t),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(StrikeLine old) => old.t != t || old.color != color;
}

/// The dashed outline of a box somebody else fills in.
class DashedBox extends CustomPainter {
  const DashedBox(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(10),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (final m in path.computeMetrics()) {
      const dash = 6.0, gap = 5.0;
      for (var d = 0.0; d < m.length; d += dash + gap) {
        canvas.drawPath(m.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedBox old) => old.color != color;
}
