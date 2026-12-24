import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'paper_look.dart';

/// Puts a marked page aside: it turns over from its bottom corner and slides
/// onto the pile of finished work.
///
/// It works on a picture of the real page, so nothing jumps when it starts.
class PageTurn extends StatelessWidget {
  const PageTurn({
    super.key,
    required this.animation,
    required this.page,
    required this.from,
    required this.to,
    required this.window,
    this.angle = 0,
  });

  /// Runs once from 0 to 1 over [duration].
  final Animation<double> animation;

  /// The page as it looked, and where it lay.
  final ui.Image page;
  final Rect from;

  /// The top of the pile, and how the page comes to rest on it.
  final Rect to;
  final double angle;

  /// The part of the screen the page was showing in.
  final Rect window;

  static const duration = Duration(milliseconds: 1050);

  /// When it touches the pile.
  static const landsAt = .9;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: Size.infinite,
      painter: _TurnPainter(this, PaperLook.of(context)),
    ),
  );
}

class _TurnPainter extends CustomPainter {
  _TurnPainter(this.turn, this.look) : super(repaint: turn.animation);

  final PageTurn turn;
  final PaperLook look;

  static double _part(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final t = turn.animation.value / PageTurn.landsAt;
    if (t >= 1) return;
    final from = turn.from;
    final w = from.width, h = from.height;
    final over = const Cubic(.5, 0, .4, 1).transform(_part(t, 0, .66));
    final go = const Cubic(.6, 0, .25, 1).transform(_part(t, .28, 1));

    // The crease starts at the bottom left corner, leaning, and is upright by
    // the time it has crossed the page.
    final lean = .42 * (1 - over);
    final slope = math.tan(lean);
    final x = -h / 2 * slope + (w + h / 2 * slope) * over;
    final crease = Offset(x, h / 2);
    final away = Offset(-math.cos(lean), math.sin(lean));
    double beyond(Offset p) =>
        (p.dx - crease.dx) * away.dx + (p.dy - crease.dy) * away.dy;
    Offset mirror(Offset p) => p - away * (2 * beyond(p));

    final whole = [Offset.zero, Offset(w, 0), Offset(w, h), Offset(0, h)];
    final still = _cut(whole, (p) => -beyond(p));
    final turned = _cut(whole, beyond);
    // Bent paper is darkest just behind the bend.
    final bend = _cut(turned, (p) => w * .11 - beyond(p));

    // The paper is held by its middle, which moves over as more of it turns.
    final share = (x / w).clamp(0.0, 1.0);
    final middle = Offset(w * (.5 + share * .5 + share * share * .5), h / 2);
    final at =
        Offset.lerp(from.center, turn.to.center, go)! -
        Offset(0, math.sin(go * math.pi) * 34);
    final scale = math.pow(turn.to.width / w, go).toDouble();

    canvas
      ..save()
      ..clipRect(
        Rect.lerp(turn.window, Offset.zero & size, _part(t, 0, .3))!,
      )
      ..translate(at.dx, at.dy)
      ..rotate(turn.angle * go)
      ..scale(scale, scale * _squash(go))
      ..translate(-middle.dx, -middle.dy);
    final edge = Paint()
      ..color = look.edge
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.1 / scale;
    if (still.length > 2) {
      final path = Path()..addPolygon(still, true);
      canvas
        ..save()
        ..clipPath(path)
        ..drawRect(Offset.zero & from.size, Paint()..color = look.face)
        ..drawImageRect(
          turn.page,
          Offset.zero &
              Size(turn.page.width.toDouble(), turn.page.height.toDouble()),
          Offset.zero & from.size,
          Paint()..filterQuality = FilterQuality.medium,
        )
        ..restore();
    }
    if (turned.length > 2) {
      final back = Path()..addPolygon([for (final p in turned) mirror(p)], true);
      canvas.drawPath(back, Paint()..color = look.back);
      if (bend.length > 2 && over < 1) {
        canvas.drawPath(
          Path()..addPolygon([for (final p in bend) mirror(p)], true),
          Paint()
            ..color = look.shade.withValues(
              alpha: 1 - _part(over, .8, 1),
            ),
        );
      }
      canvas.drawPath(back, edge);
    }
    canvas.restore();
  }

  /// The page and a sheet in the pile are not quite the same shape.
  double _squash(double go) {
    final own = turn.from.height / turn.from.width;
    final pile = turn.to.height / turn.to.width;
    return 1 + (pile / own - 1) * go;
  }

  /// The part of a flat shape where [inside] is not negative.
  static List<Offset> _cut(List<Offset> shape, double Function(Offset) inside) {
    final kept = <Offset>[];
    for (final (i, a) in shape.indexed) {
      final b = shape[(i + 1) % shape.length];
      final da = inside(a), db = inside(b);
      if (da >= 0) kept.add(a);
      if ((da > 0 && db < 0) || (da < 0 && db > 0)) {
        kept.add(Offset.lerp(a, b, da / (da - db))!);
      }
    }
    return kept;
  }

  @override
  bool shouldRepaint(_TurnPainter old) =>
      old.turn.page != turn.page || old.look != look;
}
