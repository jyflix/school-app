import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'paper_look.dart';
import 'plane_fold.dart';
import 'plane_folder.dart';

/// Hands a page in: it lifts off, folds into a paper plane, and flies away.
///
/// It works on a picture of the real page, so nothing jumps when one takes over
/// from the other. Lay it over the whole page with `Positioned.fill`.
class PlaneFlight extends StatelessWidget {
  const PlaneFlight({
    super.key,
    required this.animation,
    required this.page,
    required this.from,
    required this.window,
  });

  /// Runs once from 0 to 1 over [duration].
  final Animation<double> animation;

  /// The page as it looked, and where it lay.
  final ui.Image page;
  final Rect from;

  /// The part of the screen the page was showing in, between the title bar and
  /// the button.
  final Rect window;

  static const duration = Duration(milliseconds: 1800);

  /// When it takes off, and the screen behind may show that the work is in.
  static const launchesAt = .66;

  /// Each crease, for a small tick under the finger.
  static const creasesAt = [.3, .46, .57];

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _FlightPainter(
          animation: animation,
          page: page,
          from: from,
          window: window,
          bar: MediaQuery.paddingOf(context).top + 56,
          look: PaperLook.of(context),
          canvasColor: p.canvas,
          trail: p.inkFaint,
        ),
      ),
    );
  }
}

class _FlightPainter extends CustomPainter {
  _FlightPainter({
    required this.animation,
    required this.page,
    required this.from,
    required this.window,
    required this.bar,
    required this.look,
    required this.canvasColor,
    required this.trail,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final ui.Image page;
  final Rect from;
  final Rect window;
  final double bar;
  final PaperLook look;
  final Color canvasColor;
  final Color trail;

  static double _part(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  static const _fold = Cubic(.5, 0, .3, 1);

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final lift = Motion.move.transform(_part(t, 0, .15));
    final fold = PlaneFold(
      tuck: _fold.transform(_part(t, .06, .22)),
      corners: _fold.transform(_part(t, .14, .32)),
      // Not before the corners are down: until then the sheet still has sides.
      edges: _fold.transform(_part(t, .32, .48)),
      half: _fold.transform(_part(t, .46, .59)),
      wings: Curves.easeOutBack.transform(_part(t, .57, .7)),
      lean: -Curves.easeInOut.transform(_part(t, .6, .82)),
    );
    final fly = const Cubic(.45, .05, .75, .6).transform(_part(t, .665, .93));

    // The rest of the page steps back while the paper folds, and what is there
    // when it returns is the answer.
    final hush =
        Curves.easeOut.transform(_part(t, 0, .12)) *
        (1 - _part(t, PlaneFlight.launchesAt, .76));
    if (hush > 0) {
      canvas.drawRect(
        Rect.fromLTRB(0, bar, size.width, size.height),
        Paint()..color = canvasColor.withValues(alpha: hush),
      );
    }

    final sheet = Size(
      from.width,
      math.min(from.height, from.width * PlaneFolder.tallest),
    );
    final fit = math.min(
      .72,
      math.min(
        (size.height - bar) * .56 / sheet.height,
        size.width * .72 / sheet.width,
      ),
    );
    final stage = Offset(size.width / 2, bar + (size.height - bar) * .46);
    final path = _path(stage, size);
    if (t > PlaneFlight.launchesAt) _dots(canvas, path, fly, t);
    if (fly >= 1) return;

    final metric = path.computeMetrics().first;
    final tangent = metric.getTangentForOffset(metric.length * fly)!;
    // Drawn back a little before it goes.
    final wind = math.sin(_part(t, .55, .7) * math.pi) * 20;
    final at = fly > 0
        ? tangent.position + Offset(0, wind)
        : Offset.lerp(from.center, stage, lift)! + Offset(0, wind);
    final heading = fly > 0 ? math.pi / 2 - tangent.angle : 0.0;
    final scale = (1 + (fit - 1) * lift) * (1 - fly * .5);
    // Held by its middle, first of the whole page, then of what is folded.
    final hold = Offset.lerp(
      Offset(from.width / 2, from.height / 2),
      Offset(from.width / 2, sheet.height * .5),
      lift,
    )!;

    canvas
      ..save()
      ..clipRect(Rect.lerp(window, Offset.zero & size, lift)!)
      ..translate(at.dx, at.dy)
      ..rotate(heading)
      ..scale(scale)
      ..translate(-hold.dx, -hold.dy);
    PlaneFolder(
      size: sheet,
      look: look,
      page: page,
      pageHeight: from.height,
    ).paint(canvas, fold);
    canvas.restore();
  }

  /// Up, then over to the right and out through the corner.
  Path _path(Offset from, Size size) => Path()
    ..moveTo(from.dx, from.dy)
    ..cubicTo(
      from.dx,
      from.dy - size.height * .2,
      from.dx + size.width * .12,
      bar + size.height * .1,
      size.width + 120,
      bar - size.height * .02,
    );

  void _dots(Canvas canvas, Path path, double fly, double t) {
    final metric = path.computeMetrics().first;
    final fade = _part(t, .82, 1);
    const gap = 13.0;
    // Starts behind the tail, not under the plane.
    final reach = metric.length * fly - 46;
    final paint = Paint();
    for (var d = 0.0; d < reach; d += gap) {
      final at = metric.getTangentForOffset(d)!.position;
      final age = 1 - d / metric.length;
      final shown = (1 - (fade * 1.7 - (1 - age) * .7)).clamp(0.0, 1.0);
      if (shown <= 0) continue;
      canvas.drawCircle(
        at,
        2.1,
        paint..color = trail.withValues(alpha: .75 * shown),
      );
    }
  }

  @override
  bool shouldRepaint(_FlightPainter old) =>
      old.page != page || old.from != from || old.look != look;
}
