import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'role_ring.dart';

/// A colour that spreads over the hill from the place that was touched.
typedef Flood = ({Color color, Offset from, double spread});

/// The hill as a sundial: the colours poured over it, a mark for every hour,
/// the fin, and its shadow.
class RoleDialPainter extends CustomPainter {
  const RoleDialPainter({
    required this.ring,
    required this.radius,
    required this.ground,
    required this.floods,
    required this.place,
    required this.reach,
    required this.marks,
    this.light,
  });

  final RoleRing ring;

  /// Of the discs that stand on the ring.
  final double radius;

  /// What the hill looks like where nothing has been poured yet.
  final Color ground;
  final List<Flood> floods;

  /// The role the shadow points at, by its place on the ring, and how much of
  /// the way to it the shadow goes.
  final double place;
  final double reach;

  /// How clearly the marks show, 0 to 1.
  final double marks;

  /// How far a light has gone round the marks, 0 to 1, if there is one.
  final double? light;

  /// Between a disc and its mark, and the length of the mark.
  static const _gap = 9.0;
  static const _mark = 15.0;

  /// From a disc to the far end of its mark.
  static const room = _gap + _mark;

  @override
  void paint(Canvas canvas, Size size) {
    final foot = ring.foot;
    final fill = Paint()..color = ground;
    canvas
      ..save()
      ..clipPath(SkyPainter.frontHill(size, foot.dy - 3))
      ..drawPaint(fill);
    for (final (:color, :from, :spread) in floods) {
      canvas.drawCircle(
        from,
        _across(size, from) * spread,
        fill..color = color,
      );
    }
    final hour = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; marks > 0 && i < ring.count; i++) {
      final lit = switch (light) {
        // It is round in a third of the time, and dark for the rest.
        final light? => math.max(
          0.0,
          1 - (light * 3 - .3 - i / ring.count).abs() / .3,
        ),
        null => 0.0,
      };
      hour.color = Colors.white.withValues(alpha: (.4 + .6 * lit) * marks);
      final at = ring.at(i.toDouble());
      final way = (foot - at) / (foot - at).distance;
      canvas.drawLine(
        at + way * (radius + _gap),
        at + way * (radius + _gap + _mark * marks),
        hour,
      );
    }
    final way = ring.at(place) - foot;
    final along = way / way.distance;
    final tip = foot + along * lerpDouble(0, way.distance - radius - 7, reach)!;
    final side = Offset(-along.dy, along.dx) * 2.5;
    canvas
      ..drawPath(
        Path()
          ..moveTo(foot.dx - 15, foot.dy)
          ..lineTo(foot.dx + 15, foot.dy)
          ..lineTo(tip.dx - side.dx, tip.dy - side.dy)
          ..lineTo(tip.dx + side.dx, tip.dy + side.dy)
          ..close(),
        fill..color = const Color(0xFF0B0D14).withValues(alpha: .27),
      )
      ..restore()
      ..drawPath(
        Path()
          ..moveTo(foot.dx - 15, foot.dy + 1)
          ..lineTo(foot.dx + 15, foot.dy + 1)
          ..lineTo(foot.dx + 15, foot.dy - 25)
          ..close(),
        fill..color = Colors.white,
      );
  }

  /// To the corner of the screen that is farthest away.
  static double _across(Size size, Offset from) => Offset(
    from.dx > size.width / 2 ? from.dx : size.width - from.dx,
    from.dy > size.height / 2 ? from.dy : size.height - from.dy,
  ).distance;

  @override
  bool shouldRepaint(RoleDialPainter old) => true;
}
