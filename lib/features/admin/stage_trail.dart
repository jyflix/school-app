import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The way from a first call to the first day: a road over a hill with five
/// stops, and the school at the end of it.
@immutable
class StageTrail {
  StageTrail(this.size) {
    final p = [for (final o in _places) o.scale(size.width, size.height)];
    final before = Offset(-size.width * .06, size.height * .84);
    final after = p.last + Offset(size.width * .16, -size.height * .02);
    final all = [before - const Offset(20, 0), before, ...p, after];
    // A smooth curve through every stop.
    Path bend(Offset a, Offset b, Offset c, Offset d) {
      final first = b + (c - a) / 6;
      final second = c - (d - b) / 6;
      return Path()
        ..moveTo(b.dx, b.dy)
        ..cubicTo(first.dx, first.dy, second.dx, second.dy, c.dx, c.dy);
    }

    var length = 0.0;
    for (var i = 1; i < all.length - 2; i++) {
      final piece = bend(all[i - 1], all[i], all[i + 1], all[i + 2]);
      i == 1
          ? road.addPath(piece, Offset.zero)
          : road.extendWithPath(piece, Offset.zero);
      length += piece.computeMetrics().first.length;
      _reach.add(length);
    }
  }

  static const _places = [
    Offset(.09, .74),
    Offset(.295, .5),
    Offset(.5, .7),
    Offset(.705, .44),
    Offset(.905, .5),
  ];

  final Size size;
  final road = Path();

  /// How far along the road each stop is.
  final _reach = <double>[];

  Offset stop(AdmissionStage stage) =>
      _places[stage.index].scale(size.width, size.height);

  /// Names sit on the outside of each bend.
  static bool nameAbove(AdmissionStage stage) =>
      stage == AdmissionStage.applied || stage == AdmissionStage.offered;

  /// Part of the way from one stop to another.
  Offset between(AdmissionStage from, AdmissionStage to, double t) {
    final metric = road.computeMetrics().first;
    final a = _reach[from.index];
    final b = _reach[to.index];
    return metric.getTangentForOffset(a + (b - a) * t)!.position;
  }
}

/// The hill, the road and the school.
class TrailPainter extends CustomPainter {
  const TrailPainter(this.trail, this.colors, {this.flag = 0});

  final StageTrail trail;
  final Palette colors;

  /// How far the flag is up the pole, from 0 to 1.
  final double flag;

  @override
  void paint(Canvas canvas, Size size) {
    final p = colors;
    final w = size.width, h = size.height;
    final fill = Paint();
    canvas.drawRect(Offset.zero & size, fill..color = p.surface);
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .52)
        ..cubicTo(w * .2, h * .22, w * .42, h * .3, w * .58, h * .44)
        ..cubicTo(w * .72, h * .2, w * .9, h * .2, w, h * .32)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      fill..color = Color.lerp(p.surface, p.wash, .75)!,
    );
    _school(canvas, trail.stop(AdmissionStage.enrolled));
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .6)
        ..quadraticBezierTo(w * .5, h * .42, w, h * .56)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      fill..color = Color.lerp(p.wash, p.accent, p.isDark ? .06 : .07)!,
    );

    final road = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      trail.road,
      road
        ..strokeWidth = 17
        ..color = p.isDark ? Color.lerp(p.raised, p.ink, .1)! : p.canvas,
    );
    road
      ..strokeWidth = 2
      ..color = p.accent.withValues(alpha: .38);
    for (final metric in trail.road.computeMetrics()) {
      for (var at = 2.0; at < metric.length; at += 13) {
        canvas.drawPath(metric.extractPath(at, at + 5), road);
      }
    }
  }

  void _school(Canvas canvas, Offset door) {
    final p = colors;
    final fill = Paint();
    // Stands behind the last stop, on the brow of the hill.
    final base = Offset(door.dx - 4, door.dy - 6);
    canvas
      ..drawRect(
        Rect.fromCenter(center: base.translate(0, -16), width: 58, height: 34),
        fill..color = p.hill,
      )
      ..drawPath(
        Path()
          ..moveTo(base.dx - 17, base.dy - 33)
          ..lineTo(base.dx, base.dy - 48)
          ..lineTo(base.dx + 17, base.dy - 33)
          ..close(),
        fill..color = p.hillShade,
      );
    fill.color = Colors.white.withValues(alpha: .85);
    for (final x in [-20.0, 20.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: base.translate(x, -21),
            width: 9,
            height: 11,
          ),
          const Radius.circular(2),
        ),
        fill,
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(base.dx - .9, base.dy - 68, 1.8, 21),
      fill..color = p.inkFaint,
    );
    final top = base.dy - 54 - flag * 13;
    canvas.drawPath(
      Path()
        ..moveTo(base.dx + .9, top)
        ..lineTo(base.dx + 15, top + 4)
        ..lineTo(base.dx + .9, top + 8)
        ..close(),
      fill..color = p.accent,
    );
  }

  @override
  bool shouldRepaint(TrailPainter old) =>
      old.trail.size != trail.size || old.colors != colors || old.flag != flag;
}
